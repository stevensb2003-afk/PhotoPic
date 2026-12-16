// PhotoPic Native Windows WPD + Canon EOS PTP Pass-Through Bridge
// Zero external drivers required — uses stock Windows Portable Devices (WPD) COM APIs.
//
// Build (MSVC x64, static CRT, zero VC++ redist dependency):
//   cl /nologo /O2 /MT /EHsc /utf-8 /std:c++17 photopic_wpd_helper.cpp /Fe:photopic_wpd_helper.exe ^
//      ole32.lib oleaut32.lib portabledeviceguids.lib

#define WIN32_LEAN_AND_MEAN
#define NOMINMAX

#include <windows.h>
#include <objbase.h>
#include <objidl.h>
#include <propidl.h>
#include <PortableDevice.h>
#include <PortableDeviceApi.h>
#include <initguid.h>
#include <propkeydef.h>
#include <WpdMtpExtensions.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <cwctype>
#include <iostream>
#include <map>
#include <memory>
#include <mutex>
#include <queue>
#include <set>
#include <sstream>
#include <string>
#include <thread>
#include <unordered_map>
#include <unordered_set>
#include <vector>

#pragma comment(lib, "ole32.lib")
#pragma comment(lib, "oleaut32.lib")
#pragma comment(lib, "uuid.lib")
#pragma comment(lib, "portabledeviceguids.lib")

namespace {

// Minimal RAII COM smart pointer (avoids optional ATL dependency on Build Tools).
template <typename T>
class ComPtr {
public:
    ComPtr() = default;
    ~ComPtr() { reset(); }
    ComPtr(const ComPtr&) = delete;
    ComPtr& operator=(const ComPtr&) = delete;

    T* get() const { return ptr_; }
    T* operator->() const { return ptr_; }
    explicit operator bool() const { return ptr_ != nullptr; }

    T** put() {
        reset();
        return &ptr_;
    }

    void reset(T* p = nullptr) {
        if (ptr_) {
            ptr_->Release();
        }
        ptr_ = p;
    }

private:
    T* ptr_ = nullptr;
};

std::mutex g_stdout_mutex;
std::atomic<bool> g_shutdown{false};
std::atomic<bool> g_keep_originals{true};
std::atomic<uint64_t> g_keep_generation{0};
std::atomic<bool> g_force_refresh{false};
std::atomic<uint64_t> g_stage_seq{0};

std::string wide_to_utf8(const wchar_t* wstr) {
    if (!wstr || !*wstr) return {};
    int needed = WideCharToMultiByte(CP_UTF8, 0, wstr, -1, nullptr, 0, nullptr, nullptr);
    if (needed <= 1) return {};
    std::string out(static_cast<size_t>(needed - 1), '\0');
    WideCharToMultiByte(CP_UTF8, 0, wstr, -1, &out[0], needed, nullptr, nullptr);
    return out;
}

std::string wide_to_utf8(const std::wstring& wstr) {
    return wide_to_utf8(wstr.c_str());
}

std::wstring utf8_to_wide(const std::string& str) {
    if (str.empty()) return {};
    int needed = MultiByteToWideChar(CP_UTF8, 0, str.c_str(), -1, nullptr, 0);
    if (needed <= 1) return {};
    std::wstring out(static_cast<size_t>(needed - 1), L'\0');
    MultiByteToWideChar(CP_UTF8, 0, str.c_str(), -1, &out[0], needed);
    return out;
}

std::string to_lower_ascii(std::string s) {
    for (char& c : s) {
        if (c >= 'A' && c <= 'Z') c = static_cast<char>(c - 'A' + 'a');
    }
    return s;
}

std::wstring to_lower_wide(std::wstring s) {
    for (wchar_t& c : s) {
        c = static_cast<wchar_t>(std::towlower(c));
    }
    return s;
}

std::string json_escape(const std::string& s) {
    std::string out;
    out.reserve(s.size() + 8);
    for (unsigned char c : s) {
        switch (c) {
            case '"': out += "\\\""; break;
            case '\\': out += "\\\\"; break;
            case '\b': out += "\\b"; break;
            case '\f': out += "\\f"; break;
            case '\n': out += "\\n"; break;
            case '\r': out += "\\r"; break;
            case '\t': out += "\\t"; break;
            default:
                if (c < 0x20) {
                    char buf[8];
                    std::snprintf(buf, sizeof(buf), "\\u%04x", c);
                    out += buf;
                } else {
                    out.push_back(static_cast<char>(c));
                }
        }
    }
    return out;
}

void emit_json_line(const std::string& line) {
    std::lock_guard<std::mutex> lock(g_stdout_mutex);
    std::fwrite(line.data(), 1, line.size(), stdout);
    std::fputc('\n', stdout);
    std::fflush(stdout);
}

void emit_log(const char* level, const std::string& msg) {
    std::ostringstream oss;
    oss << "{\"event\":\"log\",\"level\":\"" << level
        << "\",\"message\":\"" << json_escape(msg) << "\"}";
    emit_json_line(oss.str());
}

void ensure_dir_recursive(const std::wstring& dir) {
    if (dir.empty()) return;
    DWORD attrs = GetFileAttributesW(dir.c_str());
    if (attrs != INVALID_FILE_ATTRIBUTES && (attrs & FILE_ATTRIBUTE_DIRECTORY)) return;
    size_t pos = dir.find_last_of(L"\\/");
    if (pos != std::wstring::npos && pos > 2) {
        ensure_dir_recursive(dir.substr(0, pos));
    }
    CreateDirectoryW(dir.c_str(), nullptr);
}

std::string sanitize_filename(const std::string& raw) {
    std::string base = raw;
    size_t slash = base.find_last_of("/\\");
    if (slash != std::string::npos) {
        base = base.substr(slash + 1);
    }
    std::string clean;
    clean.reserve(base.size());
    for (unsigned char c : base) {
        if (c < 0x20 || c == '<' || c == '>' || c == ':' || c == '"' || c == '/' || c == '\\' || c == '|' || c == '?' || c == '*') {
            continue;
        }
        clean.push_back(static_cast<char>(c));
    }
    return clean;
}

bool is_supported_image_filename(const std::string& filename) {
    size_t dot = filename.find_last_of('.');
    if (dot == std::string::npos || dot + 1 >= filename.size()) return false;
    std::string ext = to_lower_ascii(filename.substr(dot + 1));
    static const std::unordered_set<std::string> kExts = {
        // 25 RAW formats
        "dng", "cr2", "cr3", "crw", "nef", "nrw", "arw", "srf", "sr2",
        "raf", "orf", "ori", "rw2", "raw", "pef", "srw", "3fr", "fff",
        "iiq", "rwl", "erf", "mos", "mrw", "dcr", "kdc",
        // 11 compressed/mobile formats
        "jpg", "jpeg", "heic", "heif", "hif", "avif", "jxl", "webp", "png", "tif", "tiff"
    };
    return kExts.count(ext) > 0;
}

bool is_hidden_or_thumb_name(const std::wstring& name) {
    if (name.empty()) return true;
    if (name[0] == L'.') return true;
    std::wstring low = to_lower_wide(name);
    return low == L"thumbnails" || low == L".thumbnails" || low == L"thumbdata";
}

bool should_descend_wpd_folder(const std::wstring& folder_name, int depth, bool inside_media_root) {
    if (is_hidden_or_thumb_name(folder_name)) return false;
    if (depth == 0 || inside_media_root) return true;
    std::wstring low = to_lower_wide(folder_name);
    if (low.find(L"dcim") != std::wstring::npos ||
        low.find(L"camera") != std::wstring::npos ||
        low.find(L"picture") != std::wstring::npos ||
        low.find(L"photo") != std::wstring::npos ||
        low.find(L"expert") != std::wstring::npos ||
        low.find(L"raw") != std::wstring::npos ||
        low.find(L"storage") != std::wstring::npos ||
        low.find(L"almacenamiento") != std::wstring::npos ||
        low.find(L"internal") != std::wstring::npos ||
        low.find(L"interno") != std::wstring::npos ||
        low.find(L"card") != std::wstring::npos ||
        low.find(L"tarjeta") != std::wstring::npos ||
        low.find(L"slot") != std::wstring::npos ||
        low.find(L"sd") == 0 ||
        low.find(L"cf") == 0 ||
        low.find(L"phone") != std::wstring::npos ||
        low.find(L"tel") != std::wstring::npos) {
        return true;
    }
    // Classic DCF camera folders like 100CANON, 101MSDCF, 100NIKON, 100APPLE
    if (low.size() >= 4 && std::iswdigit(low[0]) && std::iswdigit(low[1]) && std::iswdigit(low[2])) {
        return true;
    }
    return false;
}

uint16_t read_u16_le(const std::vector<uint8_t>& buf, size_t off) {
    return static_cast<uint16_t>(buf[off]) | (static_cast<uint16_t>(buf[off + 1]) << 8);
}

uint32_t read_u32_le(const std::vector<uint8_t>& buf, size_t off) {
    return static_cast<uint32_t>(buf[off]) |
           (static_cast<uint32_t>(buf[off + 1]) << 8) |
           (static_cast<uint32_t>(buf[off + 2]) << 16) |
           (static_cast<uint32_t>(buf[off + 3]) << 24);
}

std::string read_cstr(const std::vector<uint8_t>& buf, size_t start, size_t limit) {
    if (start >= limit || limit > buf.size()) return {};
    size_t end = start;
    while (end < limit && buf[end] != 0) ++end;
    return std::string(reinterpret_cast<const char*>(buf.data() + start), end - start);
}

std::vector<uint8_t> build_eos_set_prop_u32(uint32_t prop_code, uint32_t value) {
    std::vector<uint8_t> out(12);
    uint32_t words[3] = {12u, prop_code, value};
    std::memcpy(out.data(), words, 12);
    return out;
}

int map_canon_battery_percent(uint32_t raw) {
    switch (raw) {
        case 4: return 100;
        case 3: return 75;
        case 2: return 50;
        case 1: return 25;
        case 0: return 5;
        default:
            if (raw >= 5 && raw <= 100) return static_cast<int>(raw);
            return -1; // AC / external power
    }
}

// ============================================================================
// WPD COM Client Helpers
// ============================================================================

HRESULT create_client_info(IPortableDeviceValues** out_info, DWORD desired_access) {
    ComPtr<IPortableDeviceValues> info;
    HRESULT hr = CoCreateInstance(
        CLSID_PortableDeviceValues, nullptr, CLSCTX_INPROC_SERVER,
        IID_PPV_ARGS(info.put()));
    if (FAILED(hr)) return hr;

    info->SetStringValue(WPD_CLIENT_NAME, L"PhotoPic");
    info->SetUnsignedIntegerValue(WPD_CLIENT_MAJOR_VERSION, 2);
    info->SetUnsignedIntegerValue(WPD_CLIENT_MINOR_VERSION, 6);
    info->SetUnsignedIntegerValue(WPD_CLIENT_REVISION, 0);
    info->SetUnsignedIntegerValue(WPD_CLIENT_SECURITY_QUALITY_OF_SERVICE, SECURITY_IMPERSONATION);
    info->SetUnsignedIntegerValue(WPD_CLIENT_DESIRED_ACCESS, desired_access);
    info->SetUnsignedIntegerValue(WPD_CLIENT_SHARE_MODE, FILE_SHARE_READ | FILE_SHARE_WRITE);

    *out_info = info.get();
    (*out_info)->AddRef();
    return S_OK;
}

HRESULT open_wpd_device(const std::wstring& device_id, IPortableDevice** out_device, bool& read_write) {
    read_write = false;
    ComPtr<IPortableDevice> dev;
    HRESULT hr = CoCreateInstance(
        CLSID_PortableDeviceFTM, nullptr, CLSCTX_INPROC_SERVER,
        IID_PPV_ARGS(dev.put()));
    if (FAILED(hr)) {
        hr = CoCreateInstance(
            CLSID_PortableDevice, nullptr, CLSCTX_INPROC_SERVER,
            IID_PPV_ARGS(dev.put()));
        if (FAILED(hr)) return hr;
    }

    ComPtr<IPortableDeviceValues> rw_info;
    if (SUCCEEDED(create_client_info(rw_info.put(), GENERIC_READ | GENERIC_WRITE))) {
        hr = dev->Open(device_id.c_str(), rw_info.get());
        if (SUCCEEDED(hr)) {
            read_write = true;
            *out_device = dev.get();
            (*out_device)->AddRef();
            return S_OK;
        }
    }

    ComPtr<IPortableDeviceValues> ro_info;
    hr = create_client_info(ro_info.put(), GENERIC_READ);
    if (FAILED(hr)) return hr;
    hr = dev->Open(device_id.c_str(), ro_info.get());
    if (SUCCEEDED(hr)) {
        read_write = false;
        *out_device = dev.get();
        (*out_device)->AddRef();
    }
    return hr;
}

int query_wpd_battery_level(IPortableDevice* device) {
    if (!device) return -1;
    ComPtr<IPortableDeviceContent> content;
    if (FAILED(device->Content(content.put())) || !content) return -1;
    ComPtr<IPortableDeviceProperties> props;
    if (FAILED(content->Properties(props.put())) || !props) return -1;
    ComPtr<IPortableDeviceKeyCollection> keys;
    if (FAILED(CoCreateInstance(CLSID_PortableDeviceKeyCollection, nullptr, CLSCTX_INPROC_SERVER,
                                IID_PPV_ARGS(keys.put())))) {
        return -1;
    }
    keys->Add(WPD_DEVICE_POWER_LEVEL);
    ComPtr<IPortableDeviceValues> values;
    if (FAILED(props->GetValues(WPD_DEVICE_OBJECT_ID, keys.get(), values.put())) || !values) {
        return -1;
    }
    ULONG level = 0;
    if (SUCCEEDED(values->GetUnsignedIntegerValue(WPD_DEVICE_POWER_LEVEL, &level)) && level <= 100) {
        return static_cast<int>(level);
    }
    return -1;
}

// ============================================================================
// WPD MTP/PTP Vendor Extension Pass-Through (for Canon EOS Direct Tethering)
// ============================================================================

struct MtpResult {
    bool ok = false;
    HRESULT hr = E_FAIL;
    uint16_t response_code = 0;
    std::vector<uint8_t> data;
};

HRESULT build_mtp_params_collection(const std::vector<uint32_t>& params,
                                    IPortableDevicePropVariantCollection** out_coll) {
    ComPtr<IPortableDevicePropVariantCollection> coll;
    HRESULT hr = CoCreateInstance(
        CLSID_PortableDevicePropVariantCollection, nullptr, CLSCTX_INPROC_SERVER,
        IID_PPV_ARGS(coll.put()));
    if (FAILED(hr)) return hr;
    for (uint32_t p : params) {
        PROPVARIANT pv;
        PropVariantInit(&pv);
        pv.vt = VT_UI4;
        pv.ulVal = p;
        hr = coll->Add(&pv);
        PropVariantClear(&pv);
        if (FAILED(hr)) return hr;
    }
    *out_coll = coll.get();
    (*out_coll)->AddRef();
    return S_OK;
}

MtpResult mtp_end_transfer(IPortableDevice* device, LPCWSTR context_cookie) {
    MtpResult res;
    if (!device || !context_cookie) return res;
    ComPtr<IPortableDeviceValues> params;
    ComPtr<IPortableDeviceValues> results;
    res.hr = CoCreateInstance(CLSID_PortableDeviceValues, nullptr, CLSCTX_INPROC_SERVER,
                              IID_PPV_ARGS(params.put()));
    if (FAILED(res.hr)) return res;

    params->SetGuidValue(WPD_PROPERTY_COMMON_COMMAND_CATEGORY,
                         WPD_COMMAND_MTP_EXT_END_DATA_TRANSFER.fmtid);
    params->SetUnsignedIntegerValue(WPD_PROPERTY_COMMON_COMMAND_ID,
                                    WPD_COMMAND_MTP_EXT_END_DATA_TRANSFER.pid);
    params->SetStringValue(WPD_PROPERTY_MTP_EXT_TRANSFER_CONTEXT, context_cookie);

    res.hr = device->SendCommand(0, params.get(), results.put());
    if (FAILED(res.hr) || !results) return res;

    HRESULT cmd_hr = S_OK;
    if (SUCCEEDED(results->GetErrorValue(WPD_PROPERTY_COMMON_HRESULT, &cmd_hr)) && FAILED(cmd_hr)) {
        res.hr = cmd_hr;
        return res;
    }
    ULONG code = 0;
    if (SUCCEEDED(results->GetUnsignedIntegerValue(WPD_PROPERTY_MTP_EXT_RESPONSE_CODE, &code))) {
        res.response_code = static_cast<uint16_t>(code & 0xFFFF);
    }
    res.ok = true;
    return res;
}

MtpResult mtp_exec_no_data(IPortableDevice* device, uint16_t op_code,
                           const std::vector<uint32_t>& op_params = {}) {
    MtpResult res;
    ComPtr<IPortableDeviceValues> params;
    ComPtr<IPortableDeviceValues> results;
    ComPtr<IPortableDevicePropVariantCollection> coll;

    res.hr = CoCreateInstance(CLSID_PortableDeviceValues, nullptr, CLSCTX_INPROC_SERVER,
                              IID_PPV_ARGS(params.put()));
    if (FAILED(res.hr)) return res;
    res.hr = build_mtp_params_collection(op_params, coll.put());
    if (FAILED(res.hr)) return res;

    params->SetGuidValue(WPD_PROPERTY_COMMON_COMMAND_CATEGORY,
                         WPD_COMMAND_MTP_EXT_EXECUTE_COMMAND_WITHOUT_DATA_PHASE.fmtid);
    params->SetUnsignedIntegerValue(WPD_PROPERTY_COMMON_COMMAND_ID,
                                    WPD_COMMAND_MTP_EXT_EXECUTE_COMMAND_WITHOUT_DATA_PHASE.pid);
    params->SetUnsignedIntegerValue(WPD_PROPERTY_MTP_EXT_OPERATION_CODE, op_code);
    params->SetIPortableDevicePropVariantCollectionValue(WPD_PROPERTY_MTP_EXT_OPERATION_PARAMS, coll.get());

    res.hr = device->SendCommand(0, params.get(), results.put());
    if (FAILED(res.hr) || !results) return res;

    HRESULT cmd_hr = S_OK;
    if (SUCCEEDED(results->GetErrorValue(WPD_PROPERTY_COMMON_HRESULT, &cmd_hr)) && FAILED(cmd_hr)) {
        res.hr = cmd_hr;
        return res;
    }
    ULONG code = 0;
    if (SUCCEEDED(results->GetUnsignedIntegerValue(WPD_PROPERTY_MTP_EXT_RESPONSE_CODE, &code))) {
        res.response_code = static_cast<uint16_t>(code & 0xFFFF);
    }
    res.ok = true;
    return res;
}

MtpResult mtp_exec_write(IPortableDevice* device, uint16_t op_code,
                         const std::vector<uint32_t>& op_params,
                         const std::vector<uint8_t>& payload) {
    MtpResult res;
    ComPtr<IPortableDeviceValues> params;
    ComPtr<IPortableDeviceValues> results;
    ComPtr<IPortableDevicePropVariantCollection> coll;

    res.hr = CoCreateInstance(CLSID_PortableDeviceValues, nullptr, CLSCTX_INPROC_SERVER,
                              IID_PPV_ARGS(params.put()));
    if (FAILED(res.hr)) return res;
    res.hr = build_mtp_params_collection(op_params, coll.put());
    if (FAILED(res.hr)) return res;

    params->SetGuidValue(WPD_PROPERTY_COMMON_COMMAND_CATEGORY,
                         WPD_COMMAND_MTP_EXT_EXECUTE_COMMAND_WITH_DATA_TO_WRITE.fmtid);
    params->SetUnsignedIntegerValue(WPD_PROPERTY_COMMON_COMMAND_ID,
                                    WPD_COMMAND_MTP_EXT_EXECUTE_COMMAND_WITH_DATA_TO_WRITE.pid);
    params->SetUnsignedIntegerValue(WPD_PROPERTY_MTP_EXT_OPERATION_CODE, op_code);
    params->SetIPortableDevicePropVariantCollectionValue(WPD_PROPERTY_MTP_EXT_OPERATION_PARAMS, coll.get());
    params->SetUnsignedLargeIntegerValue(WPD_PROPERTY_MTP_EXT_TRANSFER_TOTAL_DATA_SIZE,
                                         static_cast<ULONGLONG>(payload.size()));

    res.hr = device->SendCommand(0, params.get(), results.put());
    if (FAILED(res.hr) || !results) return res;

    HRESULT cmd_hr = S_OK;
    if (SUCCEEDED(results->GetErrorValue(WPD_PROPERTY_COMMON_HRESULT, &cmd_hr)) && FAILED(cmd_hr)) {
        res.hr = cmd_hr;
        return res;
    }

    LPWSTR ctx_cookie = nullptr;
    res.hr = results->GetStringValue(WPD_PROPERTY_MTP_EXT_TRANSFER_CONTEXT, &ctx_cookie);
    if (FAILED(res.hr) || !ctx_cookie) return res;

    ULONG optimal_chunk = 65536;
    results->GetUnsignedIntegerValue(WPD_PROPERTY_MTP_EXT_OPTIMAL_TRANSFER_BUFFER_SIZE, &optimal_chunk);
    if (optimal_chunk == 0 || optimal_chunk > 1048576) optimal_chunk = 65536;

    size_t offset = 0;
    bool write_ok = true;
    while (offset < payload.size()) {
        ULONG to_write = static_cast<ULONG>(std::min<size_t>(optimal_chunk, payload.size() - offset));
        ComPtr<IPortableDeviceValues> wparams;
        ComPtr<IPortableDeviceValues> wresults;
        res.hr = CoCreateInstance(CLSID_PortableDeviceValues, nullptr, CLSCTX_INPROC_SERVER,
                                  IID_PPV_ARGS(wparams.put()));
        if (FAILED(res.hr)) { write_ok = false; break; }

        wparams->SetGuidValue(WPD_PROPERTY_COMMON_COMMAND_CATEGORY, WPD_COMMAND_MTP_EXT_WRITE_DATA.fmtid);
        wparams->SetUnsignedIntegerValue(WPD_PROPERTY_COMMON_COMMAND_ID, WPD_COMMAND_MTP_EXT_WRITE_DATA.pid);
        wparams->SetStringValue(WPD_PROPERTY_MTP_EXT_TRANSFER_CONTEXT, ctx_cookie);
        wparams->SetUnsignedIntegerValue(WPD_PROPERTY_MTP_EXT_TRANSFER_NUM_BYTES_TO_WRITE, to_write);
        wparams->SetBufferValue(WPD_PROPERTY_MTP_EXT_TRANSFER_DATA,
                                const_cast<BYTE*>(payload.data() + offset), to_write);

        res.hr = device->SendCommand(0, wparams.get(), wresults.put());
        if (FAILED(res.hr) || !wresults) { write_ok = false; break; }
        HRESULT whr = S_OK;
        if (SUCCEEDED(wresults->GetErrorValue(WPD_PROPERTY_COMMON_HRESULT, &whr)) && FAILED(whr)) {
            res.hr = whr;
            write_ok = false;
            break;
        }
        ULONG written = to_write;
        wresults->GetUnsignedIntegerValue(WPD_PROPERTY_MTP_EXT_TRANSFER_NUM_BYTES_WRITTEN, &written);
        if (written == 0) { write_ok = false; break; }
        offset += written;
    }

    MtpResult end_res = mtp_end_transfer(device, ctx_cookie);
    CoTaskMemFree(ctx_cookie);
    if (!write_ok) return res;
    return end_res;
}

MtpResult mtp_exec_read(IPortableDevice* device, uint16_t op_code,
                        const std::vector<uint32_t>& op_params = {}) {
    MtpResult res;
    ComPtr<IPortableDeviceValues> params;
    ComPtr<IPortableDeviceValues> results;
    ComPtr<IPortableDevicePropVariantCollection> coll;

    res.hr = CoCreateInstance(CLSID_PortableDeviceValues, nullptr, CLSCTX_INPROC_SERVER,
                              IID_PPV_ARGS(params.put()));
    if (FAILED(res.hr)) return res;
    res.hr = build_mtp_params_collection(op_params, coll.put());
    if (FAILED(res.hr)) return res;

    params->SetGuidValue(WPD_PROPERTY_COMMON_COMMAND_CATEGORY,
                         WPD_COMMAND_MTP_EXT_EXECUTE_COMMAND_WITH_DATA_TO_READ.fmtid);
    params->SetUnsignedIntegerValue(WPD_PROPERTY_COMMON_COMMAND_ID,
                                    WPD_COMMAND_MTP_EXT_EXECUTE_COMMAND_WITH_DATA_TO_READ.pid);
    params->SetUnsignedIntegerValue(WPD_PROPERTY_MTP_EXT_OPERATION_CODE, op_code);
    params->SetIPortableDevicePropVariantCollectionValue(WPD_PROPERTY_MTP_EXT_OPERATION_PARAMS, coll.get());

    res.hr = device->SendCommand(0, params.get(), results.put());
    if (FAILED(res.hr) || !results) return res;

    HRESULT cmd_hr = S_OK;
    if (SUCCEEDED(results->GetErrorValue(WPD_PROPERTY_COMMON_HRESULT, &cmd_hr)) && FAILED(cmd_hr)) {
        res.hr = cmd_hr;
        return res;
    }

    // Some firmware responses return an immediate MTP error without starting a transfer context.
    LPWSTR ctx_cookie = nullptr;
    HRESULT ctx_hr = results->GetStringValue(WPD_PROPERTY_MTP_EXT_TRANSFER_CONTEXT, &ctx_cookie);
    if (FAILED(ctx_hr) || !ctx_cookie) {
        ULONG code = 0;
        if (SUCCEEDED(results->GetUnsignedIntegerValue(WPD_PROPERTY_MTP_EXT_RESPONSE_CODE, &code))) {
            res.response_code = static_cast<uint16_t>(code & 0xFFFF);
            res.ok = true;
        }
        return res;
    }

    ULONGLONG total_size = 0xFFFFFFFFULL;
    results->GetUnsignedLargeIntegerValue(WPD_PROPERTY_MTP_EXT_TRANSFER_TOTAL_DATA_SIZE, &total_size);
    ULONG optimal_chunk = 262144;
    results->GetUnsignedIntegerValue(WPD_PROPERTY_MTP_EXT_OPTIMAL_TRANSFER_BUFFER_SIZE, &optimal_chunk);
    if (optimal_chunk == 0) optimal_chunk = 262144;
    if (optimal_chunk > 1048576) optimal_chunk = 1048576;

    const bool unknown_size = (total_size == 0xFFFFFFFFULL || total_size == 0xFFFFFFFFFFFFFFFFULL);
    if (!unknown_size && total_size > 0 && total_size < 128ULL * 1024ULL * 1024ULL) {
        res.data.reserve(static_cast<size_t>(total_size));
    }

    std::vector<BYTE> scratch;
    bool read_ok = true;
    while (unknown_size || res.data.size() < total_size) {
        ULONG chunk_req = optimal_chunk;
        if (!unknown_size) {
            ULONGLONG remaining = total_size - res.data.size();
            if (remaining == 0) break;
            chunk_req = static_cast<ULONG>(std::min<ULONGLONG>(optimal_chunk, remaining));
        }
        if (scratch.size() < chunk_req) scratch.resize(chunk_req, 0);

        ComPtr<IPortableDeviceValues> rparams;
        ComPtr<IPortableDeviceValues> rresults;
        res.hr = CoCreateInstance(CLSID_PortableDeviceValues, nullptr, CLSCTX_INPROC_SERVER,
                                  IID_PPV_ARGS(rparams.put()));
        if (FAILED(res.hr)) { read_ok = false; break; }

        rparams->SetGuidValue(WPD_PROPERTY_COMMON_COMMAND_CATEGORY, WPD_COMMAND_MTP_EXT_READ_DATA.fmtid);
        rparams->SetUnsignedIntegerValue(WPD_PROPERTY_COMMON_COMMAND_ID, WPD_COMMAND_MTP_EXT_READ_DATA.pid);
        rparams->SetStringValue(WPD_PROPERTY_MTP_EXT_TRANSFER_CONTEXT, ctx_cookie);
        rparams->SetUnsignedIntegerValue(WPD_PROPERTY_MTP_EXT_TRANSFER_NUM_BYTES_TO_READ, chunk_req);
        rparams->SetBufferValue(WPD_PROPERTY_MTP_EXT_TRANSFER_DATA, scratch.data(), chunk_req);

        res.hr = device->SendCommand(0, rparams.get(), rresults.put());
        if (FAILED(res.hr) || !rresults) { read_ok = false; break; }

        HRESULT rhr = S_OK;
        if (SUCCEEDED(rresults->GetErrorValue(WPD_PROPERTY_COMMON_HRESULT, &rhr)) && FAILED(rhr)) {
            res.hr = rhr;
            read_ok = false;
            break;
        }

        ULONG actual_read = 0;
        rresults->GetUnsignedIntegerValue(WPD_PROPERTY_MTP_EXT_TRANSFER_NUM_BYTES_READ, &actual_read);

        BYTE* out_buf = nullptr;
        DWORD out_len = 0;
        if (SUCCEEDED(rresults->GetBufferValue(WPD_PROPERTY_MTP_EXT_TRANSFER_DATA, &out_buf, &out_len)) && out_buf) {
            DWORD copy_len = (actual_read > 0 && actual_read <= out_len) ? actual_read : out_len;
            if (copy_len > 0) {
                res.data.insert(res.data.end(), out_buf, out_buf + copy_len);
            }
            CoTaskMemFree(out_buf);
            if (copy_len == 0 || copy_len < chunk_req) break;
        } else {
            break;
        }
    }

    MtpResult end_res = mtp_end_transfer(device, ctx_cookie);
    CoTaskMemFree(ctx_cookie);
    if (!read_ok) return res;
    res.ok = end_res.ok;
    res.hr = end_res.hr;
    res.response_code = end_res.response_code;
    return res;
}

// ============================================================================
// Shared Device State Table
// ============================================================================

struct DeviceInfoSnapshot {
    std::wstring pnp_id;
    std::string id_utf8;
    std::string name;
    std::string manufacturer;
    std::string mode;   // "canon_ptp" | "wpd_storage" | "connecting"
    std::string status;
    int battery = -1;
    bool is_live = false;
};

struct SharedState {
    std::mutex mu;
    std::map<std::wstring, DeviceInfoSnapshot> devices;

    void upsert(const DeviceInfoSnapshot& snap) {
        {
            std::lock_guard<std::mutex> lock(mu);
            devices[snap.pnp_id] = snap;
        }
        broadcast();
    }

    void update_status(const std::wstring& pnp_id, const std::string& mode,
                       const std::string& status, bool is_live, int battery = -2) {
        {
            std::lock_guard<std::mutex> lock(mu);
            auto it = devices.find(pnp_id);
            if (it == devices.end()) return;
            it->second.mode = mode;
            it->second.status = status;
            it->second.is_live = is_live;
            if (battery != -2) it->second.battery = battery;
        }
        broadcast();
    }

    void remove(const std::wstring& pnp_id) {
        bool erased = false;
        {
            std::lock_guard<std::mutex> lock(mu);
            erased = devices.erase(pnp_id) > 0;
        }
        if (erased) broadcast();
    }

    void broadcast() {
        std::ostringstream oss;
        oss << "{\"event\":\"devices\",\"devices\":[";
        {
            std::lock_guard<std::mutex> lock(mu);
            bool first = true;
            for (const auto& kv : devices) {
                const auto& d = kv.second;
                if (!first) oss << ",";
                first = false;
                oss << "{\"id\":\"" << json_escape(d.id_utf8)
                    << "\",\"name\":\"" << json_escape(d.name)
                    << "\",\"manufacturer\":\"" << json_escape(d.manufacturer)
                    << "\",\"mode\":\"" << json_escape(d.mode)
                    << "\",\"status\":\"" << json_escape(d.status)
                    << "\",\"is_live\":" << (d.is_live ? "true" : "false")
                    << ",\"battery\":";
                if (d.battery >= 0 && d.battery <= 100) {
                    oss << d.battery;
                } else {
                    oss << "null";
                }
                oss << "}";
            }
        }
        oss << "]}";
        emit_json_line(oss.str());
    }
};

SharedState g_state;

void emit_photo_staged(const DeviceInfoSnapshot& dev, const std::string& filename,
                       const std::wstring& staged_path, uint64_t size_bytes) {
    std::ostringstream oss;
    oss << "{\"event\":\"photo\",\"device_id\":\"" << json_escape(dev.id_utf8)
        << "\",\"device_name\":\"" << json_escape(dev.name)
        << "\",\"manufacturer\":\"" << json_escape(dev.manufacturer)
        << "\",\"filename\":\"" << json_escape(filename)
        << "\",\"staged_path\":\"" << json_escape(wide_to_utf8(staged_path))
        << "\",\"size\":" << size_bytes << "}";
    emit_json_line(oss.str());
}

std::wstring make_unique_stage_file(const std::wstring& staging_root, const std::string& filename) {
    uint64_t seq = ++g_stage_seq;
    DWORD pid = GetCurrentProcessId();
    std::wstring sub = staging_root + L"\\s_" + std::to_wstring(pid) + L"_" + std::to_wstring(seq);
    ensure_dir_recursive(sub);
    return sub + L"\\" + utf8_to_wide(filename);
}

bool write_bytes_to_file(const std::wstring& path, const std::vector<uint8_t>& data) {
    if (data.empty()) return false;
    HANDLE h = CreateFileW(path.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (h == INVALID_HANDLE_VALUE) return false;
    size_t written_total = 0;
    while (written_total < data.size()) {
        DWORD to_write = static_cast<DWORD>(std::min<size_t>(1048576, data.size() - written_total));
        DWORD written = 0;
        if (!WriteFile(h, data.data() + written_total, to_write, &written, nullptr) || written == 0) {
            CloseHandle(h);
            DeleteFileW(path.c_str());
            return false;
        }
        written_total += written;
    }
    CloseHandle(h);
    return true;
}

// ============================================================================
// Canon EOS Direct PTP Engine (over Windows WPD MTP Extensions)
// ============================================================================

struct CanonEventObject {
    uint32_t handle = 0;
    uint16_t format = 0;
    uint32_t file_size = 0;
    std::string filename;
    bool is_ram_transfer = false;
};

struct CanonParsedState {
    int battery_percent = -2; // -2 unchanged
    uint32_t detected_card_dest = 0;
    uint32_t current_capture_dest = 0;
    std::vector<CanonEventObject> objects;
};

std::string normalize_canon_filename(const std::string& raw, uint16_t ofc, int counter) {
    std::string clean = sanitize_filename(raw);
    if (!clean.empty()) return clean;
    const char* ext = "JPG";
    if (ofc == 0xB101 || ofc == 0xB103) ext = "CR2";
    else if (ofc == 0xB108) ext = "CR3";
    char buf[64];
    std::snprintf(buf, sizeof(buf), "CANON_%04d.%s", counter, ext);
    return buf;
}

CanonParsedState parse_canon_eos_events(const std::vector<uint8_t>& data, int& file_counter) {
    CanonParsedState out;
    size_t offset = 0;
    while (offset + 8 <= data.size()) {
        uint32_t entry_size = read_u32_le(data, offset);
        uint32_t event_code = read_u32_le(data, offset + 4);
        if (entry_size < 8 || offset + entry_size > data.size()) break;
        if (entry_size == 8 && event_code == 0) break;

        size_t entry_end = offset + entry_size;
        switch (event_code) {
            case 0xC186: // RequestObjectTransfer
            case 0xC1A9: // RequestObjectTransfer64
                if (entry_size >= 0x14) {
                    uint32_t handle = read_u32_le(data, offset + 0x08);
                    uint16_t ofc = (entry_size >= 0x0E) ? read_u16_le(data, offset + 0x0C) : 0;
                    uint32_t fsize = (entry_size >= 0x18) ? read_u32_le(data, offset + 0x14) : 0;
                    std::string rname = (entry_size >= 0x1D) ? read_cstr(data, offset + 0x1C, entry_end) : "";
                    if (ofc != 0x3001) {
                        ++file_counter;
                        out.objects.push_back({handle, ofc, fsize, normalize_canon_filename(rname, ofc, file_counter), true});
                    }
                }
                break;

            case 0xC1B8: // RequestObjectTransfer64LFN
                if (entry_size >= 0x14) {
                    uint32_t handle = read_u32_le(data, offset + 0x08);
                    uint16_t ofc = (entry_size >= 0x0E) ? read_u16_le(data, offset + 0x0C) : 0;
                    uint32_t fsize = (entry_size >= 0x18) ? read_u32_le(data, offset + 0x14) : 0;
                    if (ofc != 0x3001) {
                        ++file_counter;
                        out.objects.push_back({handle, ofc, fsize, normalize_canon_filename("", ofc, file_counter), true});
                    }
                }
                break;

            case 0xC181: // ObjectAddedEx
                if (entry_size >= 0x24) {
                    uint32_t handle = read_u32_le(data, offset + 0x08);
                    uint16_t ofc = read_u16_le(data, offset + 0x10);
                    uint32_t fsize = read_u32_le(data, offset + 0x1C);
                    std::string rname = (entry_size >= 0x29) ? read_cstr(data, offset + 0x28, entry_end) : "";
                    if (ofc != 0x3001) {
                        ++file_counter;
                        out.objects.push_back({handle, ofc, fsize, normalize_canon_filename(rname, ofc, file_counter), false});
                    }
                }
                break;

            case 0xC1A7: // ObjectAddedEx64
            case 0xC1B6: // ObjectAddedEx64LFN
                if (entry_size >= 0x28) {
                    uint32_t handle = read_u32_le(data, offset + 0x08);
                    uint16_t ofc = read_u16_le(data, offset + 0x10);
                    uint32_t fsize = read_u32_le(data, offset + 0x1C);
                    std::string rname = (entry_size >= 0x2D) ? read_cstr(data, offset + 0x2C, entry_end) : "";
                    if (ofc != 0x3001) {
                        ++file_counter;
                        out.objects.push_back({handle, ofc, fsize, normalize_canon_filename(rname, ofc, file_counter), false});
                    }
                }
                break;

            case 0xC189: // PropValueChanged
                if (offset + 12 < entry_end) {
                    uint32_t prop_code = read_u32_le(data, offset + 8);
                    size_t val_len = entry_end - (offset + 12);
                    if (prop_code == 0xD111 && val_len >= 2) {
                        uint32_t raw_bat = read_u16_le(data, offset + 12);
                        int pct = map_canon_battery_percent(raw_bat);
                        if (pct >= 0) out.battery_percent = pct;
                    } else if (prop_code == 0xD11C && val_len >= 4) {
                        uint32_t dest = read_u32_le(data, offset + 12);
                        out.current_capture_dest = dest;
                        if ((dest & 0x03) != 0) {
                            out.detected_card_dest = dest | 0x04;
                        }
                    }
                }
                break;

            case 0xC18A: // AvailListChanged
                if (offset + 20 <= entry_end) {
                    uint32_t prop_code = read_u32_le(data, offset + 8);
                    uint32_t dpd_type = read_u32_le(data, offset + 12);
                    uint32_t count = read_u32_le(data, offset + 16);
                    if (prop_code == 0xD11C && dpd_type == 3 && count > 0) {
                        size_t n = std::min<size_t>(count, 64);
                        if (offset + 20 + n * 4 <= entry_end) {
                            for (size_t i = 0; i < n; ++i) {
                                uint32_t v = read_u32_le(data, offset + 20 + i * 4);
                                if ((v & 0x04) != 0 && (v & 0x03) != 0) {
                                    out.detected_card_dest = v;
                                    break;
                                }
                                if (out.detected_card_dest == 0 && (v & 0x03) != 0) {
                                    out.detected_card_dest = v | 0x04;
                                }
                            }
                        }
                    }
                }
                break;

            default:
                break;
        }
        offset = entry_end;
    }
    return out;
}

void canon_apply_capture_dest(IPortableDevice* device, bool keep_on_sd, uint32_t detected_card_dest) {
    if (!keep_on_sd) {
        mtp_exec_write(device, 0x9110, {}, build_eos_set_prop_u32(0xD11C, 0x04));
        mtp_exec_no_data(device, 0x911A, {0x0FFFFFFFu, 0x00001000u, 0x00000001u});
        return;
    }

    std::vector<uint32_t> candidates;
    if (detected_card_dest != 0 && (detected_card_dest & 0x03) != 0) {
        candidates.push_back(detected_card_dest | 0x04);
    }
    for (uint32_t fb : {0x06u, 0x05u}) {
        if (std::find(candidates.begin(), candidates.end(), fb) == candidates.end()) {
            candidates.push_back(fb);
        }
    }

    bool applied = false;
    for (uint32_t dest : candidates) {
        MtpResult res = mtp_exec_write(device, 0x9110, {}, build_eos_set_prop_u32(0xD11C, dest));
        if (res.ok && res.response_code == 0x2001) {
            applied = true;
            break;
        }
    }
    if (!applied) {
        // Safe fallback when no SD/CF card is inserted
        mtp_exec_write(device, 0x9110, {}, build_eos_set_prop_u32(0xD11C, 0x04));
    }
    mtp_exec_no_data(device, 0x911A, {0x0FFFFFFFu, 0x00001000u, 0x00000001u});
}

bool canon_download_and_stage(IPortableDevice* device, const CanonEventObject& obj,
                              const DeviceInfoSnapshot& dev_info, const std::wstring& staging_root) {
    std::vector<uint8_t> file_data;
    if (obj.file_size > 0 && obj.file_size < 128u * 1024u * 1024u) {
        file_data.reserve(obj.file_size);
    }

    bool ok = false;
    if (obj.is_ram_transfer || obj.file_size > 0) {
        // Match libgphoto2: standard GetPartialObject (0x101B) in 1 MB chunks first,
        // falling back to 0x9107 only if unsupported on offset 0.
        const uint32_t chunk_size = 1048576u;
        uint32_t offset = 0;
        const uint32_t total = obj.file_size;
        uint16_t primary_op = 0x101B;
        uint16_t secondary_op = 0x9107;
        bool chunks_failed = false;

        while (total == 0 || offset < total) {
            uint32_t req = (total > 0) ? std::min(chunk_size, total - offset) : chunk_size;
            MtpResult cres;
            for (int attempt = 0; attempt < 4; ++attempt) {
                if (attempt > 0) Sleep(static_cast<DWORD>(attempt * 120));
                cres = mtp_exec_read(device, primary_op, {obj.handle, offset, req});
                if (cres.ok && cres.response_code == 0x2001) break;
                if (cres.ok && cres.response_code != 0x2019 && cres.response_code != 0xA102) break;
            }
            if ((!cres.ok || cres.response_code != 0x2001) && offset == 0) {
                MtpResult alt = mtp_exec_read(device, secondary_op, {obj.handle, offset, req});
                if (alt.ok && alt.response_code == 0x2001) {
                    cres = std::move(alt);
                    std::swap(primary_op, secondary_op);
                }
            }
            if (!cres.ok || cres.response_code != 0x2001) {
                chunks_failed = true;
                break;
            }
            if (cres.data.empty()) break;
            file_data.insert(file_data.end(), cres.data.begin(), cres.data.end());
            offset += static_cast<uint32_t>(cres.data.size());
            if (total == 0 && cres.data.size() < req) break;
        }

        if (chunks_failed) {
            file_data.clear();
            MtpResult full;
            for (int attempt = 0; attempt < 3; ++attempt) {
                if (attempt > 0) Sleep(static_cast<DWORD>(attempt * 180));
                full = mtp_exec_read(device, 0x1009, {obj.handle});
                if (full.ok && full.response_code == 0x2001) break;
            }
            if (full.ok && full.response_code == 0x2001 && !full.data.empty()) {
                file_data = std::move(full.data);
                ok = true;
            }
        } else if (!file_data.empty()) {
            ok = true;
        }

        if (obj.is_ram_transfer) {
            if (ok) {
                mtp_exec_no_data(device, 0x9117, {obj.handle}); // TransferComplete
            } else {
                mtp_exec_no_data(device, 0x9118, {obj.handle}); // CancelTransfer
            }
        }
    } else {
        MtpResult full = mtp_exec_read(device, 0x1009, {obj.handle});
        if (full.ok && full.response_code == 0x2001 && !full.data.empty()) {
            file_data = std::move(full.data);
            ok = true;
        }
    }

    if (!ok || file_data.empty()) return false;

    std::wstring dest_path = make_unique_stage_file(staging_root, obj.filename);
    if (!write_bytes_to_file(dest_path, file_data)) return false;

    emit_photo_staged(dev_info, obj.filename, dest_path, static_cast<uint64_t>(file_data.size()));
    return true;
}

// Returns true if Canon EOS mode ran (until stop/disconnect), or false if this Canon body
// does not support EOS vendor opcodes and caller should fall back to standard WPD Storage sync.
bool run_canon_eos_session(IPortableDevice* device, const DeviceInfoSnapshot& initial_info,
                           const std::wstring& staging_root, std::atomic<bool>& stop_flag) {
    MtpResult remote_res = mtp_exec_no_data(device, 0x9114, {1}); // EOS_SetRemoteMode(1)
    if (!remote_res.ok || remote_res.response_code == 0x2005) {
        emit_log("info", "Canon WPD vendor PTP unavailable on " + initial_info.name + "; falling back to native WPD storage sync.");
        return false;
    }

    mtp_exec_no_data(device, 0x9115, {1}); // EOS_SetEventMode(1)
    // Unlock camera UI and leave 0xD1B0/0xD1B1 untouched (0xD1B0=0 mirror DOWN) so optical viewfinder
    // and external hot-shoe flashes work 100% natively! Never write read-only 0xD1DC.
    mtp_exec_no_data(device, 0x911C);      // EOS_ResetUILock

    int file_counter = 0;
    int battery = initial_info.battery;
    uint32_t detected_card_dest = 0;

    // Drain initial boot events (never download pre-existing photos!)
    for (int i = 0; i < 3; ++i) {
        MtpResult boot = mtp_exec_read(device, 0x9116);
        if (boot.ok && !boot.data.empty()) {
            CanonParsedState parsed = parse_canon_eos_events(boot.data, file_counter);
            if (parsed.battery_percent >= 0) battery = parsed.battery_percent;
            if (parsed.detected_card_dest != 0) detected_card_dest = parsed.detected_card_dest;
        }
        Sleep(50);
    }

    uint64_t last_keep_gen = g_keep_generation.load();
    canon_apply_capture_dest(device, g_keep_originals.load(), detected_card_dest);

    g_state.update_status(initial_info.pnp_id, "canon_ptp", "Conectado vía Canon PTP directo", true, battery);
    emit_log("info", "Canon EOS Direct PTP over WPD active on " + initial_info.name);

    std::unordered_set<uint32_t> seen_handles;
    std::unordered_map<std::string, ULONGLONG> recent_ram_names;
    int downloads_since_cap_refresh = 0;
    int consecutive_errors = 0;

    while (!g_shutdown.load() && !stop_flag.load()) {
        uint64_t cur_gen = g_keep_generation.load();
        if (cur_gen != last_keep_gen) {
            last_keep_gen = cur_gen;
            canon_apply_capture_dest(device, g_keep_originals.load(), detected_card_dest);
        }

        MtpResult ev = mtp_exec_read(device, 0x9116); // EOS_GetEvent
        if (!ev.ok) {
            ++consecutive_errors;
            if (consecutive_errors >= 12) {
                emit_log("warn", "Canon PTP poll lost connection on " + initial_info.name);
                break;
            }
            Sleep(200);
            continue;
        }
        consecutive_errors = 0;

        if (!ev.data.empty()) {
            CanonParsedState parsed = parse_canon_eos_events(ev.data, file_counter);
            if (parsed.detected_card_dest != 0) {
                detected_card_dest = parsed.detected_card_dest;
            }
            if (parsed.battery_percent >= 0 && parsed.battery_percent != battery) {
                battery = parsed.battery_percent;
                g_state.update_status(initial_info.pnp_id, "canon_ptp", "Conectado vía Canon PTP directo", true, battery);
            }

            // Process RAM transfers (0xC186) first and suppress redundant SD copies (0xC181) of the same filename.
            std::stable_sort(parsed.objects.begin(), parsed.objects.end(),
                             [](const CanonEventObject& a, const CanonEventObject& b) {
                                 return a.is_ram_transfer && !b.is_ram_transfer;
                             });

            ULONGLONG now_ms = GetTickCount64();
            for (auto it = recent_ram_names.begin(); it != recent_ram_names.end();) {
                if (now_ms - it->second > 30000ULL) it = recent_ram_names.erase(it);
                else ++it;
            }

            bool downloaded_any = false;
            for (const auto& obj : parsed.objects) {
                if (seen_handles.count(obj.handle) > 0) continue;
                seen_handles.insert(obj.handle);
                if (!is_supported_image_filename(obj.filename)) continue;

                std::string key = to_lower_ascii(obj.filename);
                if (!obj.is_ram_transfer) {
                    auto it = recent_ram_names.find(key);
                    if (it != recent_ram_names.end() && (now_ms - it->second) < 15000ULL) {
                        continue;
                    }
                } else {
                    recent_ram_names[key] = now_ms;
                }

                g_state.update_status(initial_info.pnp_id, "canon_ptp", "Descargando " + obj.filename + "...", true, battery);
                if (canon_download_and_stage(device, obj, initial_info, staging_root)) {
                    downloaded_any = true;
                    if (obj.is_ram_transfer) ++downloads_since_cap_refresh;
                }
            }
            if (downloaded_any) {
                g_state.update_status(initial_info.pnp_id, "canon_ptp", "Conectado vía Canon PTP directo", true, battery);
                if (downloads_since_cap_refresh >= 5) {
                    downloads_since_cap_refresh = 0;
                    mtp_exec_no_data(device, 0x911A, {0x0FFFFFFFu, 0x00001000u, 0x00000001u});
                }
            }
        }
        Sleep(140);
    }

    // Restore camera gracefully without forcing TFT mirror-up Live View (0xD1B0 = 1)
    mtp_exec_no_data(device, 0x911C);
    mtp_exec_no_data(device, 0x9115, {0});
    mtp_exec_no_data(device, 0x9114, {0});
    return true;
}

// ============================================================================
// Universal Native WPD Storage + Event Sync (Nikon, Sony, Android, iPhone, etc.)
// ============================================================================

class WpdEventSink final : public IPortableDeviceEventCallback {
public:
    WpdEventSink() = default;

    HRESULT STDMETHODCALLTYPE QueryInterface(REFIID riid, void** ppv) override {
        if (!ppv) return E_POINTER;
        if (riid == IID_IUnknown || riid == IID_IPortableDeviceEventCallback) {
            *ppv = static_cast<IPortableDeviceEventCallback*>(this);
            AddRef();
            return S_OK;
        }
        *ppv = nullptr;
        return E_NOINTERFACE;
    }

    ULONG STDMETHODCALLTYPE AddRef() override {
        return static_cast<ULONG>(++ref_count_);
    }

    ULONG STDMETHODCALLTYPE Release() override {
        ULONG n = static_cast<ULONG>(--ref_count_);
        if (n == 0) delete this;
        return n;
    }

    HRESULT STDMETHODCALLTYPE OnEvent(IPortableDeviceValues* pEventParameters) override {
        if (!pEventParameters) return S_OK;
        GUID event_id = GUID_NULL;
        if (SUCCEEDED(pEventParameters->GetGuidValue(WPD_EVENT_PARAMETER_EVENT_ID, &event_id)) &&
            IsEqualGUID(event_id, WPD_EVENT_OBJECT_ADDED)) {
            LPWSTR obj_id = nullptr;
            if (SUCCEEDED(pEventParameters->GetStringValue(WPD_OBJECT_ID, &obj_id)) && obj_id) {
                std::lock_guard<std::mutex> lock(mu_);
                added_ids_.push(std::wstring(obj_id));
                CoTaskMemFree(obj_id);
            }
        }
        return S_OK;
    }

    std::vector<std::wstring> drain_added() {
        std::vector<std::wstring> out;
        std::lock_guard<std::mutex> lock(mu_);
        while (!added_ids_.empty()) {
            out.push_back(std::move(added_ids_.front()));
            added_ids_.pop();
        }
        return out;
    }

private:
    std::atomic<long> ref_count_{1};
    std::mutex mu_;
    std::queue<std::wstring> added_ids_;
};

struct WpdObjectMeta {
    std::wstring object_id;
    std::wstring name;
    uint64_t size = 0;
    bool is_container = false;
};

bool query_wpd_object_meta(IPortableDeviceProperties* props, const std::wstring& obj_id, WpdObjectMeta& out) {
    out.object_id = obj_id;
    ComPtr<IPortableDeviceKeyCollection> keys;
    if (FAILED(CoCreateInstance(CLSID_PortableDeviceKeyCollection, nullptr, CLSCTX_INPROC_SERVER,
                                IID_PPV_ARGS(keys.put())))) {
        return false;
    }
    keys->Add(WPD_OBJECT_NAME);
    keys->Add(WPD_OBJECT_ORIGINAL_FILE_NAME);
    keys->Add(WPD_OBJECT_SIZE);
    keys->Add(WPD_OBJECT_CONTENT_TYPE);

    ComPtr<IPortableDeviceValues> vals;
    if (FAILED(props->GetValues(obj_id.c_str(), keys.get(), vals.put())) || !vals) {
        return false;
    }

    LPWSTR orig_name = nullptr;
    if (SUCCEEDED(vals->GetStringValue(WPD_OBJECT_ORIGINAL_FILE_NAME, &orig_name)) && orig_name) {
        out.name = orig_name;
        CoTaskMemFree(orig_name);
    }
    if (out.name.empty()) {
        LPWSTR disp_name = nullptr;
        if (SUCCEEDED(vals->GetStringValue(WPD_OBJECT_NAME, &disp_name)) && disp_name) {
            out.name = disp_name;
            CoTaskMemFree(disp_name);
        }
    }

    ULONGLONG sz = 0;
    if (SUCCEEDED(vals->GetUnsignedLargeIntegerValue(WPD_OBJECT_SIZE, &sz))) {
        out.size = sz;
    }

    GUID content_type = GUID_NULL;
    if (SUCCEEDED(vals->GetGuidValue(WPD_OBJECT_CONTENT_TYPE, &content_type))) {
        out.is_container = IsEqualGUID(content_type, WPD_CONTENT_TYPE_FOLDER) ||
                           IsEqualGUID(content_type, WPD_CONTENT_TYPE_FUNCTIONAL_OBJECT);
    }
    return !out.name.empty();
}

void walk_wpd_media_objects(IPortableDeviceContent* content, IPortableDeviceProperties* props,
                            std::vector<WpdObjectMeta>& out_files, std::atomic<bool>& stop_flag) {
    struct Node {
        std::wstring id;
        int depth;
        bool inside_media;
    };
    std::vector<Node> stack;
    stack.push_back({WPD_DEVICE_OBJECT_ID, 0, false});

    while (!stack.empty() && !g_shutdown.load() && !stop_flag.load()) {
        Node curr = std::move(stack.back());
        stack.pop_back();
        if (curr.depth > 6) continue;

        ComPtr<IEnumPortableDeviceObjectIDs> enumerator;
        if (FAILED(content->EnumObjects(0, curr.id.c_str(), nullptr, enumerator.put())) || !enumerator) {
            continue;
        }

        while (!g_shutdown.load() && !stop_flag.load()) {
            LPWSTR ids[32] = {};
            DWORD fetched = 0;
            HRESULT hr = enumerator->Next(32, ids, &fetched);
            if (FAILED(hr) || fetched == 0) break;

            for (DWORD i = 0; i < fetched; ++i) {
                std::wstring cid(ids[i]);
                CoTaskMemFree(ids[i]);
                WpdObjectMeta meta;
                if (!query_wpd_object_meta(props, cid, meta)) continue;
                if (meta.is_container) {
                    if (should_descend_wpd_folder(meta.name, curr.depth, curr.inside_media)) {
                        std::wstring low = to_lower_wide(meta.name);
                        bool media_next = curr.inside_media ||
                                          low.find(L"dcim") != std::wstring::npos ||
                                          low.find(L"camera") != std::wstring::npos ||
                                          low.find(L"picture") != std::wstring::npos;
                        stack.push_back({cid, curr.depth + 1, media_next});
                    }
                } else {
                    std::string fname = sanitize_filename(wide_to_utf8(meta.name));
                    if (!is_hidden_or_thumb_name(meta.name) && is_supported_image_filename(fname)) {
                        out_files.push_back(std::move(meta));
                    }
                }
            }
            if (hr == S_FALSE) break;
        }
    }
}

bool download_wpd_object(IPortableDeviceContent* content, const WpdObjectMeta& meta,
                         const DeviceInfoSnapshot& dev_info, const std::wstring& staging_root,
                         bool delete_after_copy) {
    ComPtr<IPortableDeviceResources> resources;
    if (FAILED(content->Transfer(resources.put())) || !resources) return false;

    DWORD optimal_buf = 262144;
    ComPtr<IStream> stream;
    HRESULT hr = resources->GetStream(meta.object_id.c_str(), WPD_RESOURCE_DEFAULT, STGM_READ,
                                      &optimal_buf, stream.put());
    if (FAILED(hr) || !stream) return false;
    if (optimal_buf == 0 || optimal_buf > 1048576) optimal_buf = 262144;

    std::string fname = sanitize_filename(wide_to_utf8(meta.name));
    if (fname.empty()) return false;
    std::wstring dest_path = make_unique_stage_file(staging_root, fname);

    HANDLE out_file = CreateFileW(dest_path.c_str(), GENERIC_WRITE, 0, nullptr,
                                  CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (out_file == INVALID_HANDLE_VALUE) return false;

    std::vector<BYTE> buf(optimal_buf);
    uint64_t total_written = 0;
    bool copy_ok = true;
    while (true) {
        ULONG bytes_read = 0;
        hr = stream->Read(buf.data(), static_cast<ULONG>(buf.size()), &bytes_read);
        if (FAILED(hr)) { copy_ok = false; break; }
        if (bytes_read == 0) break;
        DWORD written = 0;
        if (!WriteFile(out_file, buf.data(), bytes_read, &written, nullptr) || written != bytes_read) {
            copy_ok = false;
            break;
        }
        total_written += written;
        if (hr == S_FALSE) break;
    }
    CloseHandle(out_file);

    if (!copy_ok || total_written == 0) {
        DeleteFileW(dest_path.c_str());
        return false;
    }

    if (delete_after_copy) {
        ComPtr<IPortableDevicePropVariantCollection> del_ids;
        if (SUCCEEDED(CoCreateInstance(CLSID_PortableDevicePropVariantCollection, nullptr,
                                       CLSCTX_INPROC_SERVER, IID_PPV_ARGS(del_ids.put())))) {
            PROPVARIANT pv;
            PropVariantInit(&pv);
            pv.vt = VT_LPWSTR;
            pv.pwszVal = const_cast<LPWSTR>(meta.object_id.c_str());
            del_ids->Add(&pv);
            // Do not PropVariantClear since we borrowed meta.object_id.c_str()
            ComPtr<IPortableDevicePropVariantCollection> del_results;
            content->Delete(PORTABLE_DEVICE_DELETE_NO_RECURSION, del_ids.get(), del_results.put());
        }
    }

    emit_photo_staged(dev_info, fname, dest_path, total_written);
    return true;
}

void run_wpd_storage_session(IPortableDevice* device, const DeviceInfoSnapshot& initial_info,
                             const std::wstring& staging_root, std::atomic<bool>& stop_flag) {
    ComPtr<IPortableDeviceContent> content;
    if (FAILED(device->Content(content.put())) || !content) return;
    ComPtr<IPortableDeviceProperties> props;
    if (FAILED(content->Properties(props.put())) || !props) return;

    WpdEventSink* sink = new WpdEventSink();
    LPWSTR advise_cookie = nullptr;
    if (FAILED(device->Advise(0, sink, nullptr, &advise_cookie))) {
        advise_cookie = nullptr;
    }

    g_state.update_status(initial_info.pnp_id, "wpd_storage", "Indexando fotos previas (escudo anti-galería)...", true, initial_info.battery);

    std::unordered_set<std::wstring> known_ids;
    std::vector<WpdObjectMeta> initial_files;
    walk_wpd_media_objects(content.get(), props.get(), initial_files, stop_flag);
    for (const auto& f : initial_files) {
        known_ids.insert(f.object_id);
    }

    int battery = query_wpd_battery_level(device);
    if (battery < 0) battery = initial_info.battery;
    g_state.update_status(initial_info.pnp_id, "wpd_storage", "Conectado vía WPD nativo (MTP/PTP)", true, battery);
    emit_log("info", "WPD Storage Sync active on " + initial_info.name + " (baseline=" + std::to_string(known_ids.size()) + ")");

    int tick = 0;
    while (!g_shutdown.load() && !stop_flag.load()) {
        // 1. Instant event-pushed new objects
        auto pushed = sink->drain_added();
        for (const auto& obj_id : pushed) {
            if (known_ids.count(obj_id) > 0) continue;
            WpdObjectMeta meta;
            if (!query_wpd_object_meta(props.get(), obj_id, meta)) continue;
            if (meta.is_container) continue;
            std::string fname = sanitize_filename(wide_to_utf8(meta.name));
            if (is_hidden_or_thumb_name(meta.name) || !is_supported_image_filename(fname)) {
                known_ids.insert(obj_id);
                continue;
            }
            // Brief settle wait so camera finishes writing file on SD/internal storage
            Sleep(250);
            known_ids.insert(obj_id);
            g_state.update_status(initial_info.pnp_id, "wpd_storage", "Descargando " + fname + "...", true, battery);
            download_wpd_object(content.get(), meta, initial_info, staging_root, !g_keep_originals.load());
            g_state.update_status(initial_info.pnp_id, "wpd_storage", "Conectado vía WPD nativo (MTP/PTP)", true, battery);
        }

        // 2. Periodic delta walk (covers Android/iPhone/cameras that omit WPD_EVENT_OBJECT_ADDED)
        if (++tick % 3 == 0 || g_force_refresh.load()) {
            std::vector<WpdObjectMeta> current_files;
            walk_wpd_media_objects(content.get(), props.get(), current_files, stop_flag);
            for (const auto& meta : current_files) {
                if (known_ids.count(meta.object_id) > 0) continue;
                known_ids.insert(meta.object_id);
                std::string fname = sanitize_filename(wide_to_utf8(meta.name));
                g_state.update_status(initial_info.pnp_id, "wpd_storage", "Descargando " + fname + "...", true, battery);
                for (int attempt = 0; attempt < 3; ++attempt) {
                    if (attempt > 0) Sleep(static_cast<DWORD>(attempt * 250));
                    if (download_wpd_object(content.get(), meta, initial_info, staging_root, !g_keep_originals.load())) {
                        break;
                    }
                }
                g_state.update_status(initial_info.pnp_id, "wpd_storage", "Conectado vía WPD nativo (MTP/PTP)", true, battery);
            }

            if (tick % 18 == 0) {
                int nb = query_wpd_battery_level(device);
                if (nb >= 0 && nb != battery) {
                    battery = nb;
                    g_state.update_status(initial_info.pnp_id, "wpd_storage", "Conectado vía WPD nativo (MTP/PTP)", true, battery);
                }
            }
        }

        Sleep(500);
    }

    if (advise_cookie) {
        device->Unadvise(advise_cookie);
        CoTaskMemFree(advise_cookie);
    }
    sink->Release();
}

// ============================================================================
// Device Session Supervisor
// ============================================================================

struct ActiveWorker {
    std::atomic<bool> stop{false};
    std::atomic<bool> finished{false};
    std::thread thread;
};

void device_worker_main(DeviceInfoSnapshot snap, std::wstring staging_root, std::shared_ptr<ActiveWorker> self) {
    struct FinishGuard {
        std::shared_ptr<ActiveWorker> w;
        ~FinishGuard() { w->finished.store(true); }
    } guard{self};

    HRESULT hr_com = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    if (FAILED(hr_com) && hr_com != RPC_E_CHANGED_MODE) {
        g_state.update_status(snap.pnp_id, "error", "Error COM WPD", false);
        return;
    }

    ComPtr<IPortableDevice> device;
    bool read_write = false;
    HRESULT hr = E_FAIL;
    for (int attempt = 0; attempt < 3 && !g_shutdown.load() && !self->stop.load(); ++attempt) {
        hr = open_wpd_device(snap.pnp_id, device.put(), read_write);
        if (SUCCEEDED(hr) && device) break;
        Sleep(350);
    }

    if (FAILED(hr) || !device) {
        char buf[64];
        std::snprintf(buf, sizeof(buf), "Ocupado o sin permiso WPD (0x%08lX)", static_cast<unsigned long>(hr));
        g_state.update_status(snap.pnp_id, "error", buf, false);
        emit_log("error", "Failed to open WPD device " + snap.name + ": " + buf);
        if (SUCCEEDED(hr_com)) CoUninitialize();
        return;
    }

    snap.battery = query_wpd_battery_level(device.get());
    g_state.upsert(snap);

    std::string id_low = to_lower_ascii(snap.id_utf8);
    std::string mfg_low = to_lower_ascii(snap.manufacturer);
    std::string name_low = to_lower_ascii(snap.name);
    bool is_canon = (id_low.find("vid_04a9") != std::string::npos) ||
                    (mfg_low.find("canon") != std::string::npos) ||
                    (name_low.find("canon") != std::string::npos) ||
                    (name_low.find("eos") != std::string::npos);

    bool handled_by_canon = false;
    if (is_canon && read_write) {
        handled_by_canon = run_canon_eos_session(device.get(), snap, staging_root, self->stop);
    }
    if (!handled_by_canon && !g_shutdown.load() && !self->stop.load()) {
        run_wpd_storage_session(device.get(), snap, staging_root, self->stop);
    }

    device->Close();
    device.reset();
    if (SUCCEEDED(hr_com)) CoUninitialize();
}

std::wstring query_manager_string(IPortableDeviceManager* mgr, const std::wstring& id, int field) {
    DWORD len = 0;
    HRESULT hr = E_FAIL;
    if (field == 0) hr = mgr->GetDeviceFriendlyName(id.c_str(), nullptr, &len);
    else if (field == 1) hr = mgr->GetDeviceManufacturer(id.c_str(), nullptr, &len);
    else hr = mgr->GetDeviceDescription(id.c_str(), nullptr, &len);
    if (FAILED(hr) || len == 0) return {};
    std::wstring buf(len, L'\0');
    if (field == 0) hr = mgr->GetDeviceFriendlyName(id.c_str(), &buf[0], &len);
    else if (field == 1) hr = mgr->GetDeviceManufacturer(id.c_str(), &buf[0], &len);
    else hr = mgr->GetDeviceDescription(id.c_str(), &buf[0], &len);
    if (FAILED(hr)) return {};
    while (!buf.empty() && buf.back() == L'\0') buf.pop_back();
    return buf;
}

std::vector<DeviceInfoSnapshot> enumerate_wpd_devices(IPortableDeviceManager* mgr) {
    std::vector<DeviceInfoSnapshot> out;
    if (!mgr) return out;
    mgr->RefreshDeviceList();
    DWORD count = 0;
    if (FAILED(mgr->GetDevices(nullptr, &count)) || count == 0) return out;

    std::vector<LPWSTR> ids(count, nullptr);
    if (FAILED(mgr->GetDevices(ids.data(), &count))) return out;

    for (DWORD i = 0; i < count; ++i) {
        if (!ids[i]) continue;
        std::wstring pnp(ids[i]);
        CoTaskMemFree(ids[i]);

        std::wstring friendly = query_manager_string(mgr, pnp, 0);
        std::wstring mfg = query_manager_string(mgr, pnp, 1);
        std::wstring desc = query_manager_string(mgr, pnp, 2);

        if (friendly.empty()) friendly = !desc.empty() ? desc : L"Cámara USB";

        DeviceInfoSnapshot snap;
        snap.pnp_id = pnp;
        snap.id_utf8 = wide_to_utf8(pnp);
        snap.name = wide_to_utf8(friendly);
        snap.manufacturer = wide_to_utf8(mfg);
        snap.mode = "connecting";
        snap.status = "Conectando vía WPD...";
        snap.is_live = false;
        out.push_back(std::move(snap));
    }
    return out;
}

void stdin_reader_loop() {
    std::string line;
    while (std::getline(std::cin, line)) {
        if (line.find("\"quit\"") != std::string::npos) {
            g_shutdown.store(true);
            break;
        }
        if (line.find("\"set_keep_originals\"") != std::string::npos) {
            bool keep = (line.find("true") != std::string::npos);
            g_keep_originals.store(keep);
            g_keep_generation.fetch_add(1);
        } else if (line.find("\"refresh\"") != std::string::npos) {
            g_force_refresh.store(true);
        }
    }
    g_shutdown.store(true);
}

int run_self_test() {
    HRESULT hr_com = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    if (FAILED(hr_com) && hr_com != RPC_E_CHANGED_MODE) {
        std::cout << "{\"ok\":false,\"error\":\"CoInitializeEx failed\"}\n";
        return 1;
    }
    ComPtr<IPortableDeviceManager> mgr;
    HRESULT hr = CoCreateInstance(CLSID_PortableDeviceManager, nullptr, CLSCTX_INPROC_SERVER,
                                  IID_PPV_ARGS(mgr.put()));
    if (FAILED(hr) || !mgr) {
        std::cout << "{\"ok\":false,\"error\":\"PortableDeviceManager unavailable\"}\n";
        if (SUCCEEDED(hr_com)) CoUninitialize();
        return 2;
    }
    auto devs = enumerate_wpd_devices(mgr.get());
    std::cout << "{\"ok\":true,\"devices\":" << devs.size() << "}\n";
    std::cout.flush();
    mgr.reset();
    if (SUCCEEDED(hr_com)) CoUninitialize();
    return 0;
}

} // namespace

int wmain(int argc, wchar_t* argv[]) {
    bool self_test = false;
    std::wstring staging_root;

    for (int i = 1; i < argc; ++i) {
        std::wstring arg(argv[i]);
        if (arg == L"--self-test") {
            self_test = true;
        } else if (arg == L"--staging-dir" && i + 1 < argc) {
            staging_root = argv[++i];
        } else if (arg == L"--keep-originals" && i + 1 < argc) {
            std::wstring v(argv[++i]);
            g_keep_originals.store(v != L"0" && v != L"false");
        }
    }

    if (self_test) {
        return run_self_test();
    }

    if (staging_root.empty()) {
        wchar_t tmp[MAX_PATH] = {};
        GetTempPathW(MAX_PATH, tmp);
        staging_root = std::wstring(tmp) + L"PhotoPicStaging";
    }
    ensure_dir_recursive(staging_root);

    HRESULT hr_com = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    if (FAILED(hr_com) && hr_com != RPC_E_CHANGED_MODE) {
        emit_log("error", "COM initialization failed");
        return 1;
    }

    ComPtr<IPortableDeviceManager> mgr;
    HRESULT hr = CoCreateInstance(CLSID_PortableDeviceManager, nullptr, CLSCTX_INPROC_SERVER,
                                  IID_PPV_ARGS(mgr.put()));
    if (FAILED(hr) || !mgr) {
        emit_log("error", "IPortableDeviceManager creation failed");
        if (SUCCEEDED(hr_com)) CoUninitialize();
        return 2;
    }

    std::thread stdin_thread(stdin_reader_loop);
    emit_json_line("{\"event\":\"ready\"}");

    std::map<std::wstring, std::shared_ptr<ActiveWorker>> workers;

    while (!g_shutdown.load()) {
        bool forced = g_force_refresh.exchange(false);
        auto current_devices = enumerate_wpd_devices(mgr.get());
        std::set<std::wstring> active_ids;
        for (const auto& d : current_devices) {
            active_ids.insert(d.pnp_id);
        }

        // Stop workers for unplugged devices (or finished workers that need reconnect)
        for (auto it = workers.begin(); it != workers.end();) {
            bool unplugged = active_ids.count(it->first) == 0;
            bool need_restart = forced || it->second->finished.load();
            if (unplugged || need_restart) {
                it->second->stop.store(true);
                if (it->second->thread.joinable()) {
                    it->second->thread.join();
                }
                if (unplugged) {
                    g_state.remove(it->first);
                }
                it = workers.erase(it);
            } else {
                ++it;
            }
        }

        // Spawn workers for newly connected devices
        for (const auto& d : current_devices) {
            if (workers.count(d.pnp_id) == 0) {
                g_state.upsert(d);
                auto w = std::make_shared<ActiveWorker>();
                w->thread = std::thread(device_worker_main, d, staging_root, w);
                workers[d.pnp_id] = std::move(w);
            }
        }

        if (current_devices.empty() && forced) {
            g_state.broadcast();
        }

        for (int i = 0; i < 15 && !g_shutdown.load() && !g_force_refresh.load(); ++i) {
            Sleep(100);
        }
    }

    for (auto& kv : workers) {
        kv.second->stop.store(true);
        if (kv.second->thread.joinable()) {
            kv.second->thread.join();
        }
    }
    workers.clear();
    mgr.reset();

    if (stdin_thread.joinable()) {
        stdin_thread.detach();
    }
    if (SUCCEEDED(hr_com)) CoUninitialize();
    return 0;
}

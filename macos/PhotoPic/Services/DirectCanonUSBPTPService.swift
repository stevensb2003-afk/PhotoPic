import CoreGraphics
import Foundation
import IOKit
import IOKit.usb
import IOUSBHost
import ImageIO
import Observation
import os

// MARK: - Pure Canon EOS PTP Protocol Codec & Event Parser (Unit-Testable)

package enum CanonPTPCode {
    package static let canonVendorID = 0x04A9
    package static let ptpInterfaceClass = 6

    // Standard PTP Operations
    package static let getDeviceInfo: UInt16 = 0x1001
    package static let openSession: UInt16 = 0x1002
    package static let closeSession: UInt16 = 0x1003
    package static let getStorageIDs: UInt16 = 0x1004
    package static let getDevicePropDesc: UInt16 = 0x1014
    package static let getObject: UInt16 = 0x1009
    package static let getPartialObject: UInt16 = 0x101B

    // Canon EOS Operations
    package static let eosGetPartialObject: UInt16 = 0x9107
    package static let eosCapture: UInt16 = 0x910F
    package static let eosSetDevicePropValueEx: UInt16 = 0x9110
    package static let eosSetRemoteMode: UInt16 = 0x9114
    package static let eosSetEventMode: UInt16 = 0x9115
    package static let eosGetEvent: UInt16 = 0x9116
    package static let eosTransferComplete: UInt16 = 0x9117
    package static let eosCancelTransfer: UInt16 = 0x9118
    package static let eosPCHDDCapacity: UInt16 = 0x911A
    package static let eosSetUILock: UInt16 = 0x911B
    package static let eosResetUILock: UInt16 = 0x911C
    package static let eosRequestDevicePropValue: UInt16 = 0x9127
    package static let eosRemoteReleaseOn: UInt16 = 0x9128
    package static let eosRemoteReleaseOff: UInt16 = 0x9129
    package static let eosPopupBuiltinFlash: UInt16 = 0x9131
    package static let eosGetViewFinderData: UInt16 = 0x9153
    package static let eosDoAf: UInt16 = 0x9154
    package static let eosDriveLens: UInt16 = 0x9155
    package static let eosDepthOfFieldPreview: UInt16 = 0x9156
    package static let eosZoom: UInt16 = 0x9158
    package static let eosAfCancel: UInt16 = 0x9160

    // Canon EOS Device Properties
    package static let propCaptureDestination: UInt32 = 0xD11C
    package static let propSilentShutterSetting: UInt32 = 0xD129
    package static let propEVFOutputDevice: UInt32 = 0xD1B0
    package static let propEVFMode: UInt32 = 0xD1B1
    package static let propStroboFiring: UInt32 = 0xD1DC

    // EVFOutputDevice (0xD1B0) bitmask values (verified against libgphoto2 config.c):
    // 0 = Off (mirror DOWN, optical viewfinder, external hot-shoe flash works natively)
    // 1 = TFT (camera LCD Live View — mirror LOCKED UP)
    // 2 = PC  (host USB Live View — mirror LOCKED UP)
    // 3 = TFT | PC (both — mirror LOCKED UP)
    package static let evfOutputOffMirrorDown: UInt32 = 0
    package static let evfOutputTFT: UInt32 = 1
    package static let evfOutputPC: UInt32 = 2
    package static let evfOutputTFTAndPC: UInt32 = 3

    // CaptureDestination values
    package static let captureDestCardPrimary: UInt32 = 0x0001
    package static let captureDestCardSecondary: UInt32 = 0x0002
    package static let captureDestHostRAM: UInt32 = 0x0004
    package static let captureDestPrimaryAndHost: UInt32 = 0x0005
    package static let captureDestSecondaryAndHost: UInt32 = 0x0006

    // Standard PTP Responses
    package static let responseOK: UInt16 = 0x2001
    package static let responseOperationNotSupported: UInt16 = 0x2005
    package static let responseDeviceBusy: UInt16 = 0x2019
    package static let responseSessionAlreadyOpen: UInt16 = 0x201E
    package static let responseCanonNotReady: UInt16 = 0xA102

    // Canon EOS Events (inside 0x9116 GetEvent data block)
    package static let eventObjectAddedEx: UInt32 = 0xC181
    package static let eventRequestObjectTransfer: UInt32 = 0xC186
    package static let eventObjectAddedEx64: UInt32 = 0xC1A7
    package static let eventRequestObjectTransfer64: UInt32 = 0xC1A9
    package static let eventObjectAddedEx64LFN: UInt32 = 0xC1B6
    package static let eventRequestObjectTransfer64LFN: UInt32 = 0xC1B8

    // PTP Object Formats
    package static let formatFolderAssociation: UInt16 = 0x3001
    package static let formatCanonCRW: UInt16 = 0xB101
    package static let formatCanonCRW3: UInt16 = 0xB103
    package static let formatCanonCR3: UInt16 = 0xB108
}

package struct CanonEOSEventObject: Sendable, Equatable {
    package let handle: UInt32
    package let objectFormat: UInt16
    package let fileSize: UInt32
    package let filename: String
    package let isRAMTransfer: Bool

    package init(handle: UInt32, objectFormat: UInt16, fileSize: UInt32, filename: String, isRAMTransfer: Bool) {
        self.handle = handle
        self.objectFormat = objectFormat
        self.fileSize = fileSize
        self.filename = filename
        self.isRAMTransfer = isRAMTransfer
    }
}

package enum CanonUSBPTPCodec {
    package static func buildCommandContainer(opCode: UInt16, transactionID: UInt32, params: [UInt32] = []) -> Data {
        var data = Data(capacity: 12 + params.count * 4)
        appendUInt32LE(UInt32(12 + params.count * 4), to: &data)
        appendUInt16LE(1, to: &data) // Type 1 = Command Block
        appendUInt16LE(opCode, to: &data)
        appendUInt32LE(transactionID, to: &data)
        for p in params {
            appendUInt32LE(p, to: &data)
        }
        return data
    }

    package static func buildDataContainer(opCode: UInt16, transactionID: UInt32, payload: Data) -> Data {
        var data = Data(capacity: 12 + payload.count)
        appendUInt32LE(UInt32(12 + payload.count), to: &data)
        appendUInt16LE(2, to: &data) // Type 2 = Data Block
        appendUInt16LE(opCode, to: &data)
        appendUInt32LE(transactionID, to: &data)
        data.append(payload)
        return data
    }

    package static func buildSetPropUInt32Payload(propCode: UInt32, value: UInt32) -> Data {
        var payload = Data(capacity: 12)
        appendUInt32LE(12, to: &payload)
        appendUInt32LE(propCode, to: &payload)
        appendUInt32LE(value, to: &payload)
        return payload
    }

    package static func parseContainerHeader(_ data: Data) -> (length: UInt32, type: UInt16, code: UInt16, transactionID: UInt32)? {
        guard data.count >= 12 else { return nil }
        let length = readUInt32LE(data, at: 0)
        let type = readUInt16LE(data, at: 4)
        let code = readUInt16LE(data, at: 6)
        let txID = readUInt32LE(data, at: 8)
        return (length, type, code, txID)
    }

    /// Parses `0x9116` Canon EOS `GetEvent` payload into downloadable image events (ignoring directories).
    package static func parseEOSCaptureEvents(from data: Data, fallbackCounter: inout Int) -> [CanonEOSEventObject] {
        var results: [CanonEOSEventObject] = []
        var offset = 0

        while offset + 8 <= data.count {
            let entrySize = Int(readUInt32LE(data, at: offset))
            let eventCode = readUInt32LE(data, at: offset + 4)

            if entrySize == 8 && eventCode == 0 {
                break
            }
            guard entrySize >= 8, offset + entrySize <= data.count else {
                break
            }

            switch eventCode {
            case CanonPTPCode.eventRequestObjectTransfer,
                 CanonPTPCode.eventRequestObjectTransfer64:
                if entrySize >= 0x14 {
                    let handle = readUInt32LE(data, at: offset + 0x08)
                    let ofc = entrySize >= 0x0E ? readUInt16LE(data, at: offset + 0x0C) : 0
                    let fileSize = entrySize >= 0x18 ? readUInt32LE(data, at: offset + 0x14) : 0
                    let rawName = entrySize >= 0x1D ? readCString(data, at: offset + 0x1C, limit: offset + entrySize) : nil
                    if ofc != CanonPTPCode.formatFolderAssociation {
                        fallbackCounter += 1
                        let filename = normalizeFilename(rawName, ofc: ofc, counter: fallbackCounter)
                        results.append(CanonEOSEventObject(
                            handle: handle,
                            objectFormat: ofc,
                            fileSize: fileSize,
                            filename: filename,
                            isRAMTransfer: true
                        ))
                    }
                }

            case CanonPTPCode.eventRequestObjectTransfer64LFN:
                if entrySize >= 0x14 {
                    let handle = readUInt32LE(data, at: offset + 0x08)
                    let ofc = entrySize >= 0x0E ? readUInt16LE(data, at: offset + 0x0C) : 0
                    let fileSize = entrySize >= 0x18 ? readUInt32LE(data, at: offset + 0x14) : 0
                    if ofc != CanonPTPCode.formatFolderAssociation {
                        fallbackCounter += 1
                        let filename = normalizeFilename(nil, ofc: ofc, counter: fallbackCounter)
                        results.append(CanonEOSEventObject(
                            handle: handle,
                            objectFormat: ofc,
                            fileSize: fileSize,
                            filename: filename,
                            isRAMTransfer: true
                        ))
                    }
                }

            case CanonPTPCode.eventObjectAddedEx:
                if entrySize >= 0x24 {
                    let handle = readUInt32LE(data, at: offset + 0x08)
                    let ofc = readUInt16LE(data, at: offset + 0x10)
                    let fileSize = readUInt32LE(data, at: offset + 0x1C)
                    let rawName = entrySize >= 0x29 ? readCString(data, at: offset + 0x28, limit: offset + entrySize) : nil
                    if ofc != CanonPTPCode.formatFolderAssociation {
                        fallbackCounter += 1
                        let filename = normalizeFilename(rawName, ofc: ofc, counter: fallbackCounter)
                        results.append(CanonEOSEventObject(
                            handle: handle,
                            objectFormat: ofc,
                            fileSize: fileSize,
                            filename: filename,
                            isRAMTransfer: false
                        ))
                    }
                }

            case CanonPTPCode.eventObjectAddedEx64,
                 CanonPTPCode.eventObjectAddedEx64LFN:
                if entrySize >= 0x28 {
                    let handle = readUInt32LE(data, at: offset + 0x08)
                    let ofc = readUInt16LE(data, at: offset + 0x10)
                    let fileSize = readUInt32LE(data, at: offset + 0x1C)
                    let rawName = entrySize >= 0x2D ? readCString(data, at: offset + 0x2C, limit: offset + entrySize) : nil
                    if ofc != CanonPTPCode.formatFolderAssociation {
                        fallbackCounter += 1
                        let filename = normalizeFilename(rawName, ofc: ofc, counter: fallbackCounter)
                        results.append(CanonEOSEventObject(
                            handle: handle,
                            objectFormat: ofc,
                            fileSize: fileSize,
                            filename: filename,
                            isRAMTransfer: false
                        ))
                    }
                }

            default:
                break
            }

            offset += entrySize
        }

        return results
    }

    package static func normalizeFilename(_ raw: String?, ofc: UInt16, counter: Int) -> String {
        if let raw {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                return (trimmed as NSString).lastPathComponent
            }
        }
        let ext: String = switch ofc {
        case CanonPTPCode.formatCanonCRW, CanonPTPCode.formatCanonCRW3: "CR2"
        case CanonPTPCode.formatCanonCR3: "CR3"
        default: "JPG"
        }
        return String(format: "CANON_%04d.%@", counter, ext)
    }

    /// Extracts the JPEG preview payload from a Canon `0x9153` (`GetViewFinderData`) response.
    /// Parses structured `[uint32 len][uint32 type][payload]` segments (types `1`, `9`, `11` per libgphoto2)
    /// and falls back to raw `FF D8 ... FF D9` scanning if a firmware omits the record header.
    package static func extractLiveViewJPEG(from payload: Data) -> Data? {
        var offset = 0
        while offset + 8 <= payload.count {
            let segLen = Int(readUInt32LE(payload, at: offset))
            let segType = readUInt32LE(payload, at: offset + 4)
            guard segLen >= 8, offset + segLen <= payload.count else { break }
            if segType == 1 || segType == 9 || segType == 11 {
                let jpegSlice = payload.subdata(in: (offset + 8)..<(offset + segLen))
                if jpegSlice.count >= 4 && jpegSlice[0] == 0xFF && jpegSlice[1] == 0xD8 {
                    return jpegSlice
                }
            }
            offset += segLen
        }
        return PTPLiveViewService.extractEmbeddedJPEG(from: payload)
    }

    /// Scans a `0x9116` (`eosGetEvent`) payload for `0xC189` (`PropValueChanged`) on `0xD1B0` (`EVFOutputDevice`).
    /// Returns the last reported bitmask (`0` = Off/mirror DOWN, `1` = TFT, `2` = PC, `3` = TFT+PC), if present.
    package static func extractEVFOutputDeviceChange(from payload: Data) -> UInt32? {
        var offset = 0
        var latest: UInt32?
        while offset + 8 <= payload.count {
            let entrySize = Int(readUInt32LE(payload, at: offset))
            let eventCode = readUInt32LE(payload, at: offset + 4)
            if entrySize == 8 && eventCode == 0 { break }
            guard entrySize >= 8, offset + entrySize <= payload.count else { break }
            if eventCode == 0xC189, entrySize >= 16 {
                let propCode = readUInt32LE(payload, at: offset + 8)
                if propCode == CanonPTPCode.propEVFOutputDevice {
                    latest = readUInt32LE(payload, at: offset + 12)
                }
            }
            offset += entrySize
        }
        return latest
    }

    /// Deduplicates `Compu + SD` (`0x06`) double-events where Canon emits both `0xC186` (RAM transfer)
    /// and `0xC181` (SD copy) for the exact same captured file. RAM transfers always take priority.
    package static func prioritizeAndFilterCaptureEvents(
        _ events: [CanonEOSEventObject],
        seenHandles: Set<UInt32>,
        recentRAMFilenames: [String: Date],
        now: Date = Date()
    ) -> [CanonEOSEventObject] {
        let sorted = events.sorted { lhs, rhs in
            if lhs.isRAMTransfer != rhs.isRAMTransfer { return lhs.isRAMTransfer }
            return false
        }
        var batchRAMNames: Set<String> = []
        var filtered: [CanonEOSEventObject] = []
        filtered.reserveCapacity(sorted.count)

        for item in sorted {
            if seenHandles.contains(item.handle) { continue }
            let lowerName = item.filename.lowercased()
            if item.isRAMTransfer {
                batchRAMNames.insert(lowerName)
                filtered.append(item)
            } else {
                if batchRAMNames.contains(lowerName) { continue }
                if let seenAt = recentRAMFilenames[lowerName], now.timeIntervalSince(seenAt) < 15.0 {
                    continue
                }
                filtered.append(item)
            }
        }
        return filtered
    }

    package static func readUInt16LE(_ data: Data, at offset: Int) -> UInt16 {
        let base = data.startIndex + offset
        return UInt16(data[base]) | (UInt16(data[base + 1]) << 8)
    }

    package static func readUInt32LE(_ data: Data, at offset: Int) -> UInt32 {
        let base = data.startIndex + offset
        return UInt32(data[base])
            | (UInt32(data[base + 1]) << 8)
            | (UInt32(data[base + 2]) << 16)
            | (UInt32(data[base + 3]) << 24)
    }

    private static func readCString(_ data: Data, at startOffset: Int, limit: Int) -> String? {
        guard startOffset < limit, limit <= data.count else { return nil }
        let slice = data[(data.startIndex + startOffset)..<(data.startIndex + limit)]
        if let zeroIdx = slice.firstIndex(of: 0) {
            return String(data: slice[..<zeroIdx], encoding: .utf8)
        }
        return String(data: slice, encoding: .utf8)
    }

    private static func appendUInt16LE(_ value: UInt16, to data: inout Data) {
        var le = value.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }

    private static func appendUInt32LE(_ value: UInt32, to data: inout Data) {
        var le = value.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }
}

// MARK: - Low-Level Serialized IOUSBHost PTP Bulk Transport

private struct PTPBulkResult: Sendable {
    let dataPayload: Data
    let responseCode: UInt16
    let responseParams: [UInt32]
}

private enum CanonUSBTransportError: LocalizedError {
    case interfaceNotFound
    case openFailed(String)
    case endpointsMissing
    case ioFailed(String)
    case invalidHeader

    var errorDescription: String? {
        switch self {
        case .interfaceNotFound:
            return "No se encontró la interfaz USB PTP de Canon."
        case .openFailed(let detail):
            return "No se pudo tomar control exclusivo USB PTP (\(detail))."
        case .endpointsMissing:
            return "Faltan endpoints Bulk In/Out en la interfaz PTP Canon."
        case .ioFailed(let detail):
            return "Error de transferencia USB PTP: \(detail)"
        case .invalidHeader:
            return "Respuesta PTP USB incompleta o mal formada."
        }
    }
}

/// Owns exclusive `IOUSBHostInterface` + Bulk pipes on a dedicated serial queue so
/// event polling, Live View EVF frames, remote shutter, and file downloads never interleave.
private final class CanonUSBTransport: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.kairosvisuals.photopic.canonusb.io", qos: .userInitiated)
    private var hostInterface: IOUSBHostInterface?
    private var bulkOutPipe: IOUSBHostPipe?
    private var bulkInPipe: IOUSBHostPipe?
    private var transactionCounter: UInt32 = 0
    private var isClosed = false
    private let onUnexpectedDisconnect: @Sendable () -> Void

    init(onUnexpectedDisconnect: @escaping @Sendable () -> Void) {
        self.onUnexpectedDisconnect = onUnexpectedDisconnect
    }

    func open(vendorID: Int, productID: Int) async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            queue.async {
                do {
                    try self.openSync(vendorID: vendorID, productID: productID)
                    cont.resume()
                } catch {
                    cont.resume(throwing: error)
                }
            }
        }
    }

    func execute(opCode: UInt16, params: [UInt32] = [], outPayload: Data? = nil, timeout: TimeInterval = 6.0) async throws -> PTPBulkResult {
        try await withCheckedThrowingContinuation { cont in
            queue.async {
                do {
                    let result = try self.executeSync(opCode: opCode, params: params, outPayload: outPayload, timeout: timeout)
                    cont.resume(returning: result)
                } catch {
                    cont.resume(throwing: error)
                }
            }
        }
    }

    func resetTransactionCounter() async {
        await withCheckedContinuation { cont in
            queue.async {
                self.transactionCounter = 0
                cont.resume()
            }
        }
    }

    func close() {
        queue.async {
            self.closeSync()
        }
    }

    // MARK: - Serial Queue Implementation

    private func openSync(vendorID: Int, productID: Int) throws {
        closeSync()
        isClosed = false

        var opened: IOUSBHostInterface?
        var lastError: NSError?

        // Release macOS ptpcamerad first, then acquire IOUSBHostInterface before launchd/icdd respawns it.
        for attempt in 0..<10 {
            Self.killMacOSPTPDaemonSync()
            Thread.sleep(forTimeInterval: attempt == 0 ? 0.06 : 0.08)

            guard let service = Self.findCanonPTPInterfaceService(vendorID: vendorID, productID: productID) else {
                if attempt == 9 {
                    throw CanonUSBTransportError.interfaceNotFound
                }
                continue
            }

            do {
                let iface = try IOUSBHostInterface(
                    __ioService: service,
                    options: [],
                    queue: nil
                ) { [weak self] _, messageType, _ in
                    // kIOMessageServiceIsTerminated == 0xE0000010
                    if messageType == 0xE000_0010 {
                        self?.onUnexpectedDisconnect()
                    }
                }
                IOObjectRelease(service)
                opened = iface
                break
            } catch {
                lastError = error as NSError
                // Retry once with .deviceSeize on the same service if needed
                if let seized = try? IOUSBHostInterface(
                    __ioService: service,
                    options: [.deviceSeize],
                    queue: nil,
                    interestHandler: { [weak self] _, messageType, _ in
                        if messageType == 0xE000_0010 {
                            self?.onUnexpectedDisconnect()
                        }
                    }
                ) {
                    IOObjectRelease(service)
                    opened = seized
                    break
                }
                IOObjectRelease(service)
            }
        }

        guard let iface = opened else {
            throw CanonUSBTransportError.openFailed(lastError?.localizedDescription ?? "desconocido")
        }

        try? iface.setIdleTimeout(0)

        guard let (outAddr, inAddr) = Self.findBulkEndpointAddresses(on: iface) else {
            iface.destroy()
            throw CanonUSBTransportError.endpointsMissing
        }

        let outPipe = try iface.copyPipe(withAddress: Int(outAddr))
        let inPipe = try iface.copyPipe(withAddress: Int(inAddr))
        try? outPipe.clearStall()
        try? inPipe.clearStall()

        self.hostInterface = iface
        self.bulkOutPipe = outPipe
        self.bulkInPipe = inPipe
        self.transactionCounter = 0
    }

    private func closeSync() {
        isClosed = true
        if let outPipe = bulkOutPipe {
            try? outPipe.__abort(with: .synchronous)
        }
        if let inPipe = bulkInPipe {
            try? inPipe.__abort(with: .synchronous)
        }
        bulkOutPipe = nil
        bulkInPipe = nil
        hostInterface?.destroy()
        hostInterface = nil
    }

    private func executeSync(opCode: UInt16, params: [UInt32], outPayload: Data?, timeout: TimeInterval) throws -> PTPBulkResult {
        guard !isClosed, let outPipe = bulkOutPipe, let inPipe = bulkInPipe else {
            throw CanonUSBTransportError.ioFailed("Sesión USB cerrada")
        }

        let txID: UInt32
        if opCode == CanonPTPCode.openSession {
            transactionCounter = 0
            txID = 0
        } else {
            transactionCounter &+= 1
            if transactionCounter == 0 { transactionCounter = 1 }
            txID = transactionCounter
        }

        let cmdData = CanonUSBPTPCodec.buildCommandContainer(opCode: opCode, transactionID: txID, params: params)
        try writeBulk(pipe: outPipe, data: cmdData, timeout: timeout)

        if let outPayload {
            let dataPacket = CanonUSBPTPCodec.buildDataContainer(opCode: opCode, transactionID: txID, payload: outPayload)
            try writeBulk(pipe: outPipe, data: dataPacket, timeout: timeout)
        }

        // Read first Bulk-In transfer (64 KB aligned to USB packet size), skipping any 0-byte USB ZLP
        // or stale Response container (12+ bytes) left over from a prior transaction.
        var firstChunk = Data()
        var parsedFirstHeader: (length: UInt32, type: UInt16, code: UInt16, transactionID: UInt32)?
        for _ in 0..<6 {
            let candidate = try readBulkChunk(pipe: inPipe, maxBytes: 65_536, timeout: timeout)
            if candidate.isEmpty {
                continue // Skip USB 2.0 Zero-Length Packet (ZLP)
            }
            if let hdr = CanonUSBPTPCodec.parseContainerHeader(candidate) {
                if hdr.type == 3 && hdr.transactionID != txID && Int(hdr.length) == candidate.count {
                    // Discard stale Response packet (with or without params) from an earlier transaction
                    continue
                }
                firstChunk = candidate
                parsedFirstHeader = hdr
                break
            }
        }
        guard let header = parsedFirstHeader else {
            drainStaleBulkIn(pipe: inPipe)
            throw CanonUSBTransportError.invalidHeader
        }

        if header.type == 3 {
            let params = extractResponseParams(from: firstChunk)
            return PTPBulkResult(dataPayload: Data(), responseCode: header.code, responseParams: params)
        }

        guard header.type == 2 else {
            drainStaleBulkIn(pipe: inPipe)
            throw CanonUSBTransportError.invalidHeader
        }

        let totalExpected = Int(header.length)
        var assembled = Data(capacity: max(totalExpected, firstChunk.count))
        assembled.append(firstChunk)

        var emptyReads = 0
        while assembled.count < totalExpected {
            let remaining = totalExpected - assembled.count
            // Round up read request to multiple of 512 bytes (USB 2.0/3.0 maxPacketSize) to prevent overrun errors.
            let chunkRequest = min(262_144, ((remaining + 511) / 512) * 512)
            let chunk = try readBulkChunk(pipe: inPipe, maxBytes: max(512, chunkRequest), timeout: max(timeout, 10.0))
            if chunk.isEmpty {
                emptyReads += 1
                if emptyReads >= 2 { break }
                continue
            }
            emptyReads = 0
            assembled.append(chunk)
        }

        guard assembled.count >= totalExpected, totalExpected >= 12 else {
            drainStaleBulkIn(pipe: inPipe)
            throw CanonUSBTransportError.invalidHeader
        }

        let payload = assembled.subdata(in: 12..<totalExpected)

        // If Response block was concatenated right after Data block in rare firmware, parse it directly;
        // otherwise read Bulk-In (skipping any 0-byte ZLP emitted when totalExpected % 512 == 0).
        var respData = Data()
        if assembled.count >= totalExpected + 12 {
            respData = assembled.subdata(in: totalExpected..<assembled.count)
        } else {
            if assembled.count > totalExpected {
                respData.append(assembled.subdata(in: totalExpected..<assembled.count))
            }
            for _ in 0..<5 where respData.count < 12 {
                let piece = try readBulkChunk(pipe: inPipe, maxBytes: 65_536, timeout: timeout)
                if piece.isEmpty { continue } // Ignore 0-byte USB ZLP after 512-byte-aligned Data phase
                respData.append(piece)
            }
        }

        guard let respHeader = CanonUSBPTPCodec.parseContainerHeader(respData),
              respHeader.type == 3,
              respHeader.transactionID == txID || opCode == CanonPTPCode.openSession else {
            drainStaleBulkIn(pipe: inPipe)
            throw CanonUSBTransportError.invalidHeader
        }

        return PTPBulkResult(
            dataPayload: payload,
            responseCode: respHeader.code,
            responseParams: extractResponseParams(from: respData)
        )
    }

    private static func isPipeStalledError(_ error: Error) -> Bool {
        let ns = error as NSError
        // kIOUSBPipeStalled == 0xE000404F (signed -536854449)
        if ns.code == Int(Int32(bitPattern: 0xE000_404F)) { return true }
        return ns.localizedDescription.localizedCaseInsensitiveContains("stall")
    }

    private func drainStaleBulkIn(pipe: IOUSBHostPipe) {
        guard let scratch = NSMutableData(length: 65_536) else { return }
        for _ in 0..<24 {
            var got = 0
            do {
                try pipe.__sendIORequest(with: scratch, bytesTransferred: &got, completionTimeout: 0.04)
                if got == 0 { break }
            } catch {
                if Self.isPipeStalledError(error) {
                    try? pipe.clearStall()
                }
                break
            }
        }
    }

    private func writeBulk(pipe: IOUSBHostPipe, data: Data, timeout: TimeInterval) throws {
        let mutable = NSMutableData(data: data)
        var transferred: Int = 0
        do {
            try pipe.__sendIORequest(with: mutable, bytesTransferred: &transferred, completionTimeout: timeout)
        } catch {
            // Only send CLEAR_FEATURE(ENDPOINT_HALT) on real USB pipe stalls, NEVER on normal timeouts
            // (blindly calling clearStall() resets USB 2.0 DATA0/DATA1 toggle on Canon DIGIC 5+ and freezes the pipe).
            if Self.isPipeStalledError(error) {
                try? pipe.clearStall()
            }
            throw CanonUSBTransportError.ioFailed(error.localizedDescription)
        }
    }

    private func readBulkChunk(pipe: IOUSBHostPipe, maxBytes: Int, timeout: TimeInterval) throws -> Data {
        guard let mutable = NSMutableData(length: maxBytes) else {
            throw CanonUSBTransportError.ioFailed("Sin memoria para buffer USB")
        }
        var transferred: Int = 0
        do {
            try pipe.__sendIORequest(with: mutable, bytesTransferred: &transferred, completionTimeout: timeout)
        } catch {
            if Self.isPipeStalledError(error) {
                try? pipe.clearStall()
            }
            throw CanonUSBTransportError.ioFailed(error.localizedDescription)
        }
        return Data(bytes: mutable.bytes, count: transferred)
    }

    private func extractResponseParams(from resp: Data) -> [UInt32] {
        guard resp.count > 12 else { return [] }
        var params: [UInt32] = []
        var offset = 12
        while offset + 4 <= resp.count {
            params.append(CanonUSBPTPCodec.readUInt32LE(resp, at: offset))
            offset += 4
        }
        return params
    }

    // MARK: - IOKit Discovery Helpers

    private static func findCanonPTPInterfaceService(vendorID: Int, productID: Int) -> io_service_t? {
        guard let matching = IOServiceMatching("IOUSBHostInterface") as NSMutableDictionary? else { return nil }

        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }

        while case let service = IOIteratorNext(iterator), service != 0 {
            var propsRef: Unmanaged<CFMutableDictionary>?
            if IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
               let dict = propsRef?.takeRetainedValue() as? [String: Any] {
                let intfClass = dict["bInterfaceClass"] as? Int ?? -1
                let vid = (dict["idVendor"] as? Int) ?? parentIntProperty(service, key: "idVendor")
                let pid = (dict["idProduct"] as? Int) ?? parentIntProperty(service, key: "idProduct")
                if intfClass == CanonPTPCode.ptpInterfaceClass && vid == vendorID && (productID == 0 || pid == productID) {
                    return service // Caller owns & releases
                }
            }
            IOObjectRelease(service)
        }
        return nil
    }

    private static func parentIntProperty(_ service: io_registry_entry_t, key: String) -> Int? {
        var parent: io_registry_entry_t = 0
        guard IORegistryEntryGetParentEntry(service, kIOServicePlane, &parent) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(parent) }
        return IORegistryEntryCreateCFProperty(parent, key as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? Int
    }

    private static func findBulkEndpointAddresses(on interface: IOUSBHostInterface) -> (outAddr: UInt8, inAddr: UInt8)? {
        let cfg = interface.configurationDescriptor
        let intf = interface.interfaceDescriptor
        let totalLength = Int(cfg.pointee.wTotalLength)
        guard totalLength >= 9 else { return nil }

        let raw = Data(bytes: cfg, count: totalLength)
        let targetInterfaceNumber = intf.pointee.bInterfaceNumber
        let targetAltSetting = intf.pointee.bAlternateSetting

        var outAddr: UInt8?
        var inAddr: UInt8?
        var offset = 0
        var insideTargetInterface = false

        while offset + 2 <= raw.count {
            let len = Int(raw[offset])
            let descType = raw[offset + 1]
            guard len >= 2, offset + len <= raw.count else { break }

            if descType == UInt8(kUSBInterfaceDesc) && len >= 9 {
                let ifaceNum = raw[offset + 2]
                let altSetting = raw[offset + 3]
                insideTargetInterface = (ifaceNum == targetInterfaceNumber && altSetting == targetAltSetting)
            } else if insideTargetInterface && descType == UInt8(kUSBEndpointDesc) && len >= 7 {
                let addr = raw[offset + 2]
                let transferType = raw[offset + 3] & 0x03 // 2 == Bulk
                if transferType == 2 {
                    if (addr & 0x80) == 0 {
                        outAddr = addr
                    } else {
                        inAddr = addr
                    }
                }
            }
            offset += len
        }

        if let outAddr, let inAddr {
            return (outAddr, inAddr)
        }
        return nil
    }

    private static func killMacOSPTPDaemonSync() {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        task.arguments = ["-9", "PTPCamera", "ptpcamerad"]
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        try? task.run()
        task.waitUntilExit()
    }
}

// MARK: - MainActor Direct Canon EOS Tethering & Live View Service

/// Direct zero-index USB PTP tethering & Live View engine for Canon EOS bodies (e.g. 70D, 80D, R-series).
/// Bypasses Apple `ptpcamerad` so connection opens in <1s even with thousands of photos on SD,
/// and supports RAM-direct PC capture when `keepOriginalsOnDevice == false`.
@MainActor
@Observable
package final class DirectCanonUSBPTPService {
    private let logger = Logger(subsystem: "com.kairosvisuals.photopic", category: "DirectCanonPTP")

    private struct SessionContext {
        var profile: KnownDevice
        let transport: CanonUSBTransport
        var sessionTask: Task<Void, Never>?
        var wantsLiveView: Bool = false
        var liveViewActiveOnCamera: Bool = false
        var liveViewOnFrame: (@MainActor (CGImage) -> Void)?
        var liveViewOnError: (@MainActor (String) -> Void)?
        var isTriggeringShutter: Bool = false
        var postCaptureCooldownUntil: Date = .distantPast
        var fileCounter: Int = 0
        var seenHandles: Set<UInt32> = []
        var recentRAMFilenames: [String: Date] = [:]
        var pendingCaptures: [CanonEOSEventObject] = []
        var cameraReportedEVFOutputDevice: UInt32?
        var activeDownloads: Int = 0
        var downloadsSinceCapacityRefresh: Int = 0
        var lastCaptureDestIsHostRAM: Bool = false
    }

    private var sessions: [String: SessionContext] = [:]

    package private(set) var isDirectLiveViewStreaming = false
    package private(set) var directLiveViewFPS = 0
    package var directLiveViewStatusNote: String?
    package private(set) var controlSnapshots: [String: CameraControlSnapshot] = [:]
    package var inlineFeedbackNote: String?

    private var activeLiveFingerprint: String?

    package var onStatusChanged: ((String, DeviceConnectionStatus, Int?) -> Void)?
    package var onFileStaged: ((URL, String, KnownDevice) -> Void)?
    package var onCaptureError: ((String, String) -> Void)?

    package init() {}

    package func hasSession(for fingerprint: String) -> Bool {
        sessions[fingerprint] != nil
    }

    package func seedSnapshotForTesting(fingerprint: String, snapshot: CameraControlSnapshot) {
        controlSnapshots[fingerprint] = snapshot
    }

    package func openSession(profile: KnownDevice) {
        let fp = profile.fingerprint
        closeSession(for: fp, emitStatus: false)

        onStatusChanged?(fp, .connecting, nil)

        let transport = CanonUSBTransport { [weak self] in
            Task { @MainActor [weak self] in
                self?.handlePhysicalDisconnect(for: fp)
            }
        }

        let ctx = SessionContext(profile: profile, transport: transport)
        sessions[fp] = ctx

        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await transport.open(vendorID: profile.usbVendorID, productID: profile.usbProductID)

                // OpenSession(1); if already open from previous run, close and reopen cleanly.
                var openRes = try await transport.execute(opCode: CanonPTPCode.openSession, params: [1])
                if openRes.responseCode == CanonPTPCode.responseSessionAlreadyOpen {
                    _ = try? await transport.execute(opCode: CanonPTPCode.closeSession)
                    await transport.resetTransactionCounter()
                    openRes = try await transport.execute(opCode: CanonPTPCode.openSession, params: [1])
                }
                guard openRes.responseCode == CanonPTPCode.responseOK || openRes.responseCode == CanonPTPCode.responseSessionAlreadyOpen else {
                    throw CanonUSBTransportError.ioFailed(String(format: "OpenSession rechazado (0x%04X)", openRes.responseCode))
                }

                // Enable Canon EOS Remote + Event mode (< 200ms, ZERO SD catalog scan!)
                let remoteRes = try await transport.execute(opCode: CanonPTPCode.eosSetRemoteMode, params: [1])
                guard remoteRes.responseCode != CanonPTPCode.responseOperationNotSupported else {
                    throw CanonUSBTransportError.ioFailed("Este modelo Canon no soporta RemoteMode PTP directo.")
                }
                _ = try await transport.execute(opCode: CanonPTPCode.eosSetEventMode, params: [1])
                // Unlock camera UI so dials, menus, Q-screen, and hot-shoe flash stay 100% responsive.
                // NEVER touch EVFOutputDevice (0xD1B0) or EVFMode (0xD1B1) on connect:
                // leaving 0xD1B0 = 0 (mirror DOWN) keeps optical viewfinder and external hot-shoe flashes working natively.
                _ = try? await transport.execute(opCode: CanonPTPCode.eosResetUILock)

                // Drain boot property snapshots from eosGetEvent (matches libgphoto2 camera_prepare_canon_eos_capture)
                var snapshot = CameraControlSnapshot(
                    deviceName: profile.alias,
                    isDemoMode: false,
                    isMirrorDownOpticalFlashMode: true,
                    flashAccessory: .externalHotShoe,
                    keepOriginalsOnSD: profile.keepOriginalsOnDevice
                )
                var bootReportedEVF: UInt32?
                for attempt in 0..<3 {
                    if attempt > 0 { try? await Task.sleep(for: .milliseconds(50)) }
                    if let bootRes = try? await transport.execute(opCode: CanonPTPCode.eosGetEvent), !bootRes.dataPayload.isEmpty {
                        CanonEOSPropertyParser.applyEvents(from: bootRes.dataPayload, into: &snapshot)
                        if let evfVal = CanonUSBPTPCodec.extractEVFOutputDeviceChange(from: bootRes.dataPayload) {
                            bootReportedEVF = evfVal
                        }
                    }
                }
                // If the camera was left stuck in mirror-up EVF mode (e.g. after a crash or previous session),
                // drop the mirror cleanly back to 0xD1B0 = 0 so optical viewfinder & external hot-shoe flash work immediately.
                if let bootReportedEVF, bootReportedEVF != CanonPTPCode.evfOutputOffMirrorDown {
                    await self.dropMirrorToOpticalViewfinder(transport: transport)
                }
                snapshot.isMirrorDownOpticalFlashMode = true
                snapshot.keepOriginalsOnSD = profile.keepOriginalsOnDevice

                guard var activeCtx = self.sessions[fp] else {
                    transport.close()
                    return
                }
                activeCtx.lastCaptureDestIsHostRAM = !profile.keepOriginalsOnDevice
                self.sessions[fp] = activeCtx
                self.controlSnapshots[fp] = snapshot
                self.inlineFeedbackNote = nil

                // Apply CaptureDestination (`Compu + SD` = 0x06/0x05 or `Solo Compu` = 0x04) + PCHDDCapacity
                await self.applyCaptureDestination(transport: transport, keepOriginalsOnDevice: profile.keepOriginalsOnDevice, fingerprint: fp)

                self.onStatusChanged?(fp, .connectedReady, snapshot.batteryPercent)
                self.startUnifiedSessionLoop(for: fp)
            } catch {
                self.logger.error("Direct Canon openSession failed: \(error.localizedDescription, privacy: .public)")
                transport.close()
                self.sessions.removeValue(forKey: fp)
                self.controlSnapshots.removeValue(forKey: fp)
                self.onStatusChanged?(fp, .error(message: error.localizedDescription), nil)
            }
        }
    }

    package func closeSession(for fingerprint: String, emitStatus: Bool = true) {
        if activeLiveFingerprint == fingerprint {
            isDirectLiveViewStreaming = false
            directLiveViewFPS = 0
            directLiveViewStatusNote = nil
            activeLiveFingerprint = nil
        }
        controlSnapshots.removeValue(forKey: fingerprint)
        guard let ctx = sessions.removeValue(forKey: fingerprint) else { return }
        ctx.sessionTask?.cancel()
        let transport = ctx.transport
        let wasLiveView = ctx.liveViewActiveOnCamera || ctx.wantsLiveView
        Task.detached(priority: .userInitiated) {
            if wasLiveView {
                // Drop mirror cleanly back to optical viewfinder (0xD1B0 = 0 = Off), NEVER 1 (TFT mirror-up)
                let outOff = CanonUSBPTPCodec.buildSetPropUInt32Payload(
                    propCode: CanonPTPCode.propEVFOutputDevice,
                    value: CanonPTPCode.evfOutputOffMirrorDown
                )
                _ = try? await transport.execute(opCode: CanonPTPCode.eosSetDevicePropValueEx, outPayload: outOff, timeout: 1.5)
            }
            _ = try? await transport.execute(opCode: CanonPTPCode.eosResetUILock, timeout: 1.5)
            _ = try? await transport.execute(opCode: CanonPTPCode.eosSetEventMode, params: [0], timeout: 1.5)
            _ = try? await transport.execute(opCode: CanonPTPCode.eosSetRemoteMode, params: [0], timeout: 1.5)
            _ = try? await transport.execute(opCode: CanonPTPCode.closeSession, timeout: 1.5)
            transport.close()
        }
        if emitStatus {
            onStatusChanged?(fingerprint, .detectedNotConnected, nil)
        }
    }

    package func updateProfile(_ profile: KnownDevice) {
        let fp = profile.fingerprint
        guard var ctx = sessions[fp] else { return }
        let keepChanged = ctx.profile.keepOriginalsOnDevice != profile.keepOriginalsOnDevice
        ctx.profile = profile
        sessions[fp] = ctx
        controlSnapshots[fp]?.keepOriginalsOnSD = profile.keepOriginalsOnDevice

        if keepChanged {
            let transport = ctx.transport
            Task { @MainActor [weak self] in
                await self?.applyCaptureDestination(transport: transport, keepOriginalsOnDevice: profile.keepOriginalsOnDevice, fingerprint: fp)
            }
        }
    }

    package func popupBuiltinFlash(for fingerprint: String) async -> Bool {
        guard let ctx = sessions[fingerprint] else { return false }
        let transport = ctx.transport
        do {
            _ = try? await transport.execute(opCode: CanonPTPCode.eosResetUILock, timeout: 2.0)
            let stroboEnable = CanonUSBPTPCodec.buildSetPropUInt32Payload(propCode: CanonPTPCode.propStroboFiring, value: 0)
            _ = try? await transport.execute(opCode: CanonPTPCode.eosSetDevicePropValueEx, outPayload: stroboEnable, timeout: 2.0)
            let res = try await transport.execute(opCode: CanonPTPCode.eosPopupBuiltinFlash, timeout: 4.0)
            if res.responseCode == CanonPTPCode.responseOK {
                inlineFeedbackNote = "Flash interno levantado."
                return true
            }
            inlineFeedbackNote = "La cámara no pudo levantar el flash interno (revisá el dial físico o si hay algo bloqueando la zapata)."
            return false
        } catch {
            inlineFeedbackNote = "No se pudo levantar el flash interno."
            return false
        }
    }

    // MARK: - Adaptive Camera Controls & Safe External Hot-Shoe Flash

    package func setCameraProperty(for fingerprint: String, property: CameraPropertyID, rawValue: UInt32) async -> Bool {
        guard let ctx = sessions[fingerprint] else { return false }
        let transport = ctx.transport
        let payload = CanonEOSPropertyParser.buildSetPropertyPayload(property: property, rawValue: rawValue)

        do {
            var res = try await transport.execute(opCode: CanonPTPCode.eosSetDevicePropValueEx, outPayload: payload, timeout: 3.0)
            for backoffMs in [100, 200] where res.responseCode == CanonPTPCode.responseDeviceBusy || res.responseCode == CanonPTPCode.responseCanonNotReady {
                try? await Task.sleep(for: .milliseconds(backoffMs))
                res = try await transport.execute(opCode: CanonPTPCode.eosSetDevicePropValueEx, outPayload: payload, timeout: 3.0)
            }
            guard res.responseCode == CanonPTPCode.responseOK else {
                inlineFeedbackNote = "La cámara no permitió cambiar \(property.shortLabel) en este modo (revisá el dial físico)."
                return false
            }
            controlSnapshots[fingerprint]?.applyDemoChange(property: property, rawValue: rawValue)
            inlineFeedbackNote = nil
            return true
        } catch {
            inlineFeedbackNote = "No se pudo aplicar \(property.shortLabel): \(error.localizedDescription)"
            return false
        }
    }

    package func setFlashAccessory(for fingerprint: String, accessory: FlashAccessorySelection) async {
        controlSnapshots[fingerprint]?.flashAccessory = accessory
        switch accessory {
        case .externalHotShoe:
            // Only attempt SilentShutter (0xD129 = 0) if the camera actually advertises it as writable;
            // NEVER write read-only 0xD1DC (StroboFiring) and NEVER invoke 0x9131 built-in flash popup.
            if controlSnapshots[fingerprint]?.controls[.silentShutter]?.isWritable == true {
                _ = await setCameraProperty(for: fingerprint, property: .silentShutter, rawValue: 0)
            }
            inlineFeedbackNote = "Flash Externo (Zapata) activo: el flash interno permanecerá cerrado y protegido."
        case .disabled:
            if controlSnapshots[fingerprint]?.controls[.stroboFiring]?.isWritable == true {
                _ = await setCameraProperty(for: fingerprint, property: .stroboFiring, rawValue: 1)
            }
            inlineFeedbackNote = "Disparo de flash desactivado en cámara."
        case .builtinPopup:
            inlineFeedbackNote = "Modo Flash Interno listo (solo usá el botón manual si la zapata superior está libre)."
        }
    }

    package func engageOpticalHotShoeFlashMode(for fingerprint: String) async {
        // Stop Live View cleanly FIRST (awaited inside the unified session loop, zero racing tasks!)
        await stopLiveViewAndWait(for: fingerprint)
        if let ctx = sessions[fingerprint] {
            let transport = ctx.transport
            await dropMirrorToOpticalViewfinder(transport: transport)
            if controlSnapshots[fingerprint]?.controls[.silentShutter]?.isWritable == true {
                let silentOff = CanonEOSPropertyParser.buildSetPropertyPayload(property: .silentShutter, rawValue: 0)
                _ = try? await transport.execute(opCode: CanonPTPCode.eosSetDevicePropValueEx, outPayload: silentOff, timeout: 2.0)
            }
            _ = try? await transport.execute(opCode: CanonPTPCode.eosResetUILock, timeout: 1.5)
        }
        controlSnapshots[fingerprint]?.applyDemoChange(property: .silentShutter, rawValue: 0)
        controlSnapshots[fingerprint]?.flashAccessory = .externalHotShoe
        controlSnapshots[fingerprint]?.isMirrorDownOpticalFlashMode = true
        inlineFeedbackNote = "Espejo abajo (0xD1B0=0) · Flash de Zapata listo: dispará desde la cámara o aquí; tus fotos siguen llegando al Mac."
    }

    package func triggerAutofocus(for fingerprint: String, cancel: Bool = false) async -> Bool {
        guard let ctx = sessions[fingerprint] else { return false }
        let opCode = cancel ? CanonPTPCode.eosAfCancel : CanonPTPCode.eosDoAf
        do {
            let res = try await ctx.transport.execute(opCode: opCode, timeout: 4.0)
            if res.responseCode == CanonPTPCode.responseOK {
                inlineFeedbackNote = cancel ? "Enfoque AF detenido." : "Enfoque AF ejecutado."
                return true
            }
            inlineFeedbackNote = "No se pudo enfocar ahora (revisá que el lente esté en AF y no esté muy cerca)."
            return false
        } catch {
            inlineFeedbackNote = "Error al ejecutar AF."
            return false
        }
    }

    package func driveManualFocus(for fingerprint: String, near: Bool, stepSize: UInt32 = 2) async -> Bool {
        guard let ctx = sessions[fingerprint] else { return false }
        let clamped = max(1, min(3, stepSize))
        let param: UInt32 = near ? clamped : (clamped | 0x8000)
        do {
            let res = try await ctx.transport.execute(opCode: CanonPTPCode.eosDriveLens, params: [param], timeout: 3.0)
            if res.responseCode == CanonPTPCode.responseOK {
                inlineFeedbackNote = near ? "Enfoque movido más cerca." : "Enfoque movido más lejos."
                return true
            }
            inlineFeedbackNote = "El motor de enfoque no respondió (revisá que el lente esté en modo AF durante Vista en Vivo)."
            return false
        } catch {
            inlineFeedbackNote = "Error al ajustar foco del lente."
            return false
        }
    }

    package func setLiveViewZoom(for fingerprint: String, zoomFactor: UInt32) async -> Bool {
        guard let ctx = sessions[fingerprint], [1, 5, 10].contains(zoomFactor) else { return false }
        do {
            let res = try await ctx.transport.execute(opCode: CanonPTPCode.eosZoom, params: [zoomFactor], timeout: 3.0)
            if res.responseCode == CanonPTPCode.responseOK {
                controlSnapshots[fingerprint]?.liveViewZoom = zoomFactor
                inlineFeedbackNote = nil
                return true
            }
            inlineFeedbackNote = "No se pudo cambiar el zoom del visor (\(zoomFactor)x)."
            return false
        } catch {
            inlineFeedbackNote = "Error cambiando zoom del visor."
            return false
        }
    }

    package func setDOFPreview(for fingerprint: String, enabled: Bool) async -> Bool {
        guard let ctx = sessions[fingerprint] else { return false }
        do {
            let res = try await ctx.transport.execute(
                opCode: CanonPTPCode.eosDepthOfFieldPreview,
                params: [enabled ? 1 : 0],
                timeout: 3.0
            )
            if res.responseCode == CanonPTPCode.responseOK {
                controlSnapshots[fingerprint]?.isDOFPreviewActive = enabled
                inlineFeedbackNote = nil
                return true
            }
            inlineFeedbackNote = "La previsualización de profundidad de campo (DOF) requiere Vista en Vivo activa."
            return false
        } catch {
            inlineFeedbackNote = "No se pudo cambiar DOF."
            return false
        }
    }

    package func triggerRemoteShutter(for fingerprint: String) async -> Bool {
        guard let ctx = sessions[fingerprint] else { return false }
        let transport = ctx.transport
        sessions[fingerprint]?.isTriggeringShutter = true
        // Pause EVF polling until the unified session loop polls 0x9116 and downloads the captured photo.
        sessions[fingerprint]?.postCaptureCooldownUntil = Date().addingTimeInterval(1.4)
        defer {
            sessions[fingerprint]?.isTriggeringShutter = false
            sessions[fingerprint]?.postCaptureCooldownUntil = Date().addingTimeInterval(1.2)
        }

        // Refresh PC HDD capacity if camera's RAM shot counter is getting low (mirrors libgphoto2 library.c:6295).
        if ctx.lastCaptureDestIsHostRAM, (controlSnapshots[fingerprint]?.availableShots ?? 999) < 100 {
            _ = try? await transport.execute(
                opCode: CanonPTPCode.eosPCHDDCapacity,
                params: [0x0FFF_FFFF, 0x0000_1000, 0x0000_0001],
                timeout: 3.0
            )
        }

        // Drain pending camera events through ingestEventPayload (NEVER discard 0x9116 data or 0xC186 handles are lost!).
        if let preEv = try? await transport.execute(opCode: CanonPTPCode.eosGetEvent, timeout: 3.0), !preEv.dataPayload.isEmpty {
            await ingestEventPayload(preEv.dataPayload, transport: transport, for: fingerprint)
        }

        let isManualFocus = controlSnapshots[fingerprint]?.controls[.focusMode]?.currentValue == 3
        // Second parameter of RemoteReleaseOn: 0 = AF enabled, 1 = AF disabled (immediate shutter without AF hang).
        let afParam: UInt32 = isManualFocus ? 1 : 0

        var didHalfPress = false
        var didFullPress = false
        do {
            let halfPress = try await transport.execute(
                opCode: CanonPTPCode.eosRemoteReleaseOn,
                params: [1, afParam],
                timeout: 8.0
            )
            if halfPress.responseCode == CanonPTPCode.responseOperationNotSupported {
                let capRes = try await transport.execute(opCode: CanonPTPCode.eosCapture, timeout: 10.0)
                return capRes.responseCode == CanonPTPCode.responseOK
            }
            didHalfPress = (halfPress.responseCode == CanonPTPCode.responseOK)

            // Poll events briefly for AF lock (up to 350ms in AF, 70ms in MF) matching libgphoto2.
            let waitMs = isManualFocus ? 70 : 350
            try? await Task.sleep(for: .milliseconds(waitMs))
            if let afEv = try? await transport.execute(opCode: CanonPTPCode.eosGetEvent, timeout: 3.0), !afEv.dataPayload.isEmpty {
                await ingestEventPayload(afEv.dataPayload, transport: transport, for: fingerprint)
            }

            var fullPress = try await transport.execute(
                opCode: CanonPTPCode.eosRemoteReleaseOn,
                params: [2, afParam],
                timeout: 10.0
            )
            // If AF-locked full press returned Busy/AF-fail, retry once with AF-disabled (param2 = 1) so studio shots fire cleanly.
            if fullPress.responseCode != CanonPTPCode.responseOK && afParam == 0 {
                fullPress = try await transport.execute(
                    opCode: CanonPTPCode.eosRemoteReleaseOn,
                    params: [2, 1],
                    timeout: 10.0
                )
            }
            didFullPress = (fullPress.responseCode == CanonPTPCode.responseOK)

            try? await Task.sleep(for: .milliseconds(60))
            let fullRelease = try await transport.execute(opCode: CanonPTPCode.eosRemoteReleaseOff, params: [2], timeout: 5.0)
            didFullPress = false
            // CRITICAL: Preserve any 0xC186/0xC181 capture events that arrive right after RemoteReleaseOff(2)!
            if let postEv = try? await transport.execute(opCode: CanonPTPCode.eosGetEvent, timeout: 3.0), !postEv.dataPayload.isEmpty {
                await ingestEventPayload(postEv.dataPayload, transport: transport, for: fingerprint)
            }
            _ = try? await transport.execute(opCode: CanonPTPCode.eosRemoteReleaseOff, params: [1], timeout: 5.0)
            didHalfPress = false
            return fullPress.responseCode == CanonPTPCode.responseOK || fullRelease.responseCode == CanonPTPCode.responseOK
        } catch {
            // Always release virtual shutter buttons so Canon 70D physical buttons/menus NEVER stay locked!
            if didFullPress {
                _ = try? await transport.execute(opCode: CanonPTPCode.eosRemoteReleaseOff, params: [2], timeout: 2.0)
            }
            if didHalfPress {
                _ = try? await transport.execute(opCode: CanonPTPCode.eosRemoteReleaseOff, params: [1], timeout: 2.0)
            }
            onCaptureError?(fingerprint, error.localizedDescription)
            return false
        }
    }

    // MARK: - Direct USB Live View (Unified Single-Loop State Machine — Zero USB Contention)

    package func startLiveView(
        for fingerprint: String,
        onFrame: @escaping @MainActor (CGImage) -> Void,
        onError: @escaping @MainActor (String) -> Void
    ) {
        if let prevFP = activeLiveFingerprint, prevFP != fingerprint {
            sessions[prevFP]?.wantsLiveView = false
            sessions[prevFP]?.liveViewOnFrame = nil
            sessions[prevFP]?.liveViewOnError = nil
        }

        guard var ctx = sessions[fingerprint] else {
            isDirectLiveViewStreaming = false
            activeLiveFingerprint = nil
            onError("La cámara Canon aún no tiene sesión USB abierta.")
            return
        }

        ctx.wantsLiveView = true
        ctx.liveViewOnFrame = onFrame
        ctx.liveViewOnError = onError
        sessions[fingerprint] = ctx

        activeLiveFingerprint = fingerprint
        isDirectLiveViewStreaming = true
        controlSnapshots[fingerprint]?.isMirrorDownOpticalFlashMode = false
        directLiveViewStatusNote = "Activando visor USB directo en \(ctx.profile.alias)..."
    }

    package func stopLiveView() {
        let fp = activeLiveFingerprint
        isDirectLiveViewStreaming = false
        directLiveViewFPS = 0
        directLiveViewStatusNote = nil
        activeLiveFingerprint = nil
        if let fp, var ctx = sessions[fp] {
            ctx.wantsLiveView = false
            ctx.liveViewOnFrame = nil
            ctx.liveViewOnError = nil
            sessions[fp] = ctx
        }
    }

    /// Cleanly signals the unified loop to stop Live View and waits until `0xD1B0 = 0` (mirror DOWN) has completed.
    package func stopLiveViewAndWait(for fingerprint: String) async {
        if activeLiveFingerprint == fingerprint {
            isDirectLiveViewStreaming = false
            directLiveViewFPS = 0
            directLiveViewStatusNote = nil
            activeLiveFingerprint = nil
        }
        if var ctx = sessions[fingerprint] {
            ctx.wantsLiveView = false
            ctx.liveViewOnFrame = nil
            ctx.liveViewOnError = nil
            sessions[fingerprint] = ctx
        }
        // Wait up to 1.5s for the unified session loop to finish any in-flight command and drop the mirror cleanly.
        for _ in 0..<30 {
            guard let ctx = sessions[fingerprint] else { break }
            if !ctx.liveViewActiveOnCamera { break }
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    private func enableLiveViewOnCamera(transport: CanonUSBTransport, fingerprint: String) async throws -> Bool {
        // Only disable Silent LV via 0xD129 if camera reports it writable & non-zero; never touch read-only 0xD1DC.
        if controlSnapshots[fingerprint]?.controls[.silentShutter]?.isWritable == true,
           controlSnapshots[fingerprint]?.silentShutterValue != 0 {
            let silentOff = CanonUSBPTPCodec.buildSetPropUInt32Payload(propCode: CanonPTPCode.propSilentShutterSetting, value: 0)
            _ = try? await transport.execute(opCode: CanonPTPCode.eosSetDevicePropValueEx, outPayload: silentOff, timeout: 2.0)
        }

        let evfPayload = CanonUSBPTPCodec.buildSetPropUInt32Payload(propCode: CanonPTPCode.propEVFMode, value: 1)
        let evfModeRes = try await transport.execute(opCode: CanonPTPCode.eosSetDevicePropValueEx, outPayload: evfPayload, timeout: 3.0)
        try? await Task.sleep(for: .milliseconds(150))

        // Route Live View to PC (0xD1B0 = 2); fall back to TFT+PC (3) only if a body rejects 2.
        let outPayload2 = CanonUSBPTPCodec.buildSetPropUInt32Payload(
            propCode: CanonPTPCode.propEVFOutputDevice,
            value: CanonPTPCode.evfOutputPC
        )
        var outRes = try await transport.execute(opCode: CanonPTPCode.eosSetDevicePropValueEx, outPayload: outPayload2, timeout: 3.0)
        if outRes.responseCode != CanonPTPCode.responseOK {
            let outPayload3 = CanonUSBPTPCodec.buildSetPropUInt32Payload(
                propCode: CanonPTPCode.propEVFOutputDevice,
                value: CanonPTPCode.evfOutputTFTAndPC
            )
            outRes = try await transport.execute(opCode: CanonPTPCode.eosSetDevicePropValueEx, outPayload: outPayload3, timeout: 3.0)
        }
        try? await Task.sleep(for: .milliseconds(150))
        _ = try? await transport.execute(opCode: CanonPTPCode.eosResetUILock, timeout: 2.0)
        if let lvEv = try? await transport.execute(opCode: CanonPTPCode.eosGetEvent, timeout: 3.0), !lvEv.dataPayload.isEmpty {
            await ingestEventPayload(lvEv.dataPayload, transport: transport, for: fingerprint)
        }
        return evfModeRes.responseCode == CanonPTPCode.responseOK || outRes.responseCode == CanonPTPCode.responseOK
    }

    private func dropMirrorToOpticalViewfinder(transport: CanonUSBTransport) async {
        // 0xD1B0 = 0 (Off): drops reflex mirror DOWN back to normal optical viewfinder & hot-shoe flash mode.
        // Never sets 0xD1B1 = 0 so the camera's own physical Live View button stays enabled.
        let outOff = CanonUSBPTPCodec.buildSetPropUInt32Payload(
            propCode: CanonPTPCode.propEVFOutputDevice,
            value: CanonPTPCode.evfOutputOffMirrorDown
        )
        if var res = try? await transport.execute(opCode: CanonPTPCode.eosSetDevicePropValueEx, outPayload: outOff, timeout: 2.5) {
            for backoff in [120, 220] where res.responseCode == CanonPTPCode.responseDeviceBusy || res.responseCode == CanonPTPCode.responseCanonNotReady {
                try? await Task.sleep(for: .milliseconds(backoff))
                if let retry = try? await transport.execute(opCode: CanonPTPCode.eosSetDevicePropValueEx, outPayload: outOff, timeout: 2.5) {
                    res = retry
                }
            }
        }
        _ = try? await transport.execute(opCode: CanonPTPCode.eosResetUILock, timeout: 2.0)
    }

    nonisolated private static func decodeLiveViewCGImage(from payload: Data) async -> CGImage? {
        await Task.detached(priority: .userInitiated) {
            guard let jpeg = CanonUSBPTPCodec.extractLiveViewJPEG(from: payload),
                  let src = CGImageSourceCreateWithData(jpeg as CFData, nil) else {
                return nil
            }
            return CGImageSourceCreateImageAtIndex(src, 0, nil)
        }.value
    }

    // MARK: - Private Event Poll & Download Pipeline

    private func applyCaptureDestination(transport: CanonUSBTransport, keepOriginalsOnDevice: Bool, fingerprint: String) async {
        if !keepOriginalsOnDevice {
            if controlSnapshots[fingerprint]?.currentCaptureDestRaw != CanonPTPCode.captureDestHostRAM {
                let payload = CanonUSBPTPCodec.buildSetPropUInt32Payload(
                    propCode: CanonPTPCode.propCaptureDestination,
                    value: CanonPTPCode.captureDestHostRAM
                )
                let res = try? await transport.execute(opCode: CanonPTPCode.eosSetDevicePropValueEx, outPayload: payload)
                if res?.responseCode == CanonPTPCode.responseOK {
                    controlSnapshots[fingerprint]?.currentCaptureDestRaw = CanonPTPCode.captureDestHostRAM
                }
            }
            _ = try? await transport.execute(
                opCode: CanonPTPCode.eosPCHDDCapacity,
                params: [0x0FFF_FFFF, 0x0000_1000, 0x0000_0001]
            )
            controlSnapshots[fingerprint]?.keepOriginalsOnSD = false
            sessions[fingerprint]?.lastCaptureDestIsHostRAM = true
        } else {
            // Connected to PhotoPic: ONLY allow Card + Host bitmasks (0x06 = Compu+SD, 0x05 = Compu+CF),
            // NEVER card-only (0x01/0x02), and fall back to Host-only (0x04 = Solo Compu) if no card is inserted!
            var orderedCandidates: [UInt32] = []
            if let detected = controlSnapshots[fingerprint]?.detectedCardCaptureDest {
                let withHost = (detected & 0x03) != 0 ? (detected | CanonPTPCode.captureDestHostRAM) : CanonPTPCode.captureDestSecondaryAndHost
                orderedCandidates.append(withHost)
            }
            for fallback in [
                CanonPTPCode.captureDestSecondaryAndHost,
                CanonPTPCode.captureDestPrimaryAndHost
            ] where !orderedCandidates.contains(fallback) {
                orderedCandidates.append(fallback)
            }

            var appliedDest: UInt32?
            if let current = controlSnapshots[fingerprint]?.currentCaptureDestRaw,
               (current & 0x04) != 0 && (current & 0x03) != 0 {
                appliedDest = current
            } else {
                for candidate in orderedCandidates {
                    let payload = CanonUSBPTPCodec.buildSetPropUInt32Payload(
                        propCode: CanonPTPCode.propCaptureDestination,
                        value: candidate
                    )
                    let res = try? await transport.execute(opCode: CanonPTPCode.eosSetDevicePropValueEx, outPayload: payload)
                    if res?.responseCode == CanonPTPCode.responseOK {
                        appliedDest = candidate
                        break
                    }
                }
            }

            if let appliedDest {
                _ = try? await transport.execute(
                    opCode: CanonPTPCode.eosPCHDDCapacity,
                    params: [0x0FFF_FFFF, 0x0000_1000, 0x0000_0001]
                )
                controlSnapshots[fingerprint]?.currentCaptureDestRaw = appliedDest
                controlSnapshots[fingerprint]?.keepOriginalsOnSD = true
                sessions[fingerprint]?.lastCaptureDestIsHostRAM = (appliedDest & 0x04) != 0
                logger.notice("Canon CaptureDestination configured to 0x\(String(appliedDest, radix: 16), privacy: .public) (SD + Mac)")
                return
            }

            // Fall back safely to Host RAM if no SD/CF card is inserted
            let ramPayload = CanonUSBPTPCodec.buildSetPropUInt32Payload(
                propCode: CanonPTPCode.propCaptureDestination,
                value: CanonPTPCode.captureDestHostRAM
            )
            _ = try? await transport.execute(opCode: CanonPTPCode.eosSetDevicePropValueEx, outPayload: ramPayload)
            _ = try? await transport.execute(
                opCode: CanonPTPCode.eosPCHDDCapacity,
                params: [0x0FFF_FFFF, 0x0000_1000, 0x0000_0001]
            )
            controlSnapshots[fingerprint]?.currentCaptureDestRaw = CanonPTPCode.captureDestHostRAM
            controlSnapshots[fingerprint]?.keepOriginalsOnSD = false
            sessions[fingerprint]?.lastCaptureDestIsHostRAM = true
            inlineFeedbackNote = "No se detectó tarjeta SD en la cámara; guardando directo en el Mac."
        }
    }

    /// Parses EVERY post-boot `0x9116` (`eosGetEvent`) payload so `0xC186` RAM handles are NEVER dropped on the floor.
    private func ingestEventPayload(_ payload: Data, transport: CanonUSBTransport, for fingerprint: String) async {
        guard var latestCtx = sessions[fingerprint] else { return }

        let rawEvents = CanonUSBPTPCodec.parseEOSCaptureEvents(
            from: payload,
            fallbackCounter: &latestCtx.fileCounter
        )
        if !rawEvents.isEmpty {
            latestCtx.pendingCaptures.append(contentsOf: rawEvents)
        }
        if let evfVal = CanonUSBPTPCodec.extractEVFOutputDeviceChange(from: payload) {
            latestCtx.cameraReportedEVFOutputDevice = evfVal
        }
        let now = Date()
        latestCtx.recentRAMFilenames = latestCtx.recentRAMFilenames.filter { now.timeIntervalSince($0.value) < 30.0 }
        sessions[fingerprint] = latestCtx

        var snap = controlSnapshots[fingerprint] ?? CameraControlSnapshot(
            deviceName: latestCtx.profile.alias,
            isDemoMode: false,
            keepOriginalsOnSD: latestCtx.profile.keepOriginalsOnDevice
        )
        let previousBattery = snap.batteryPercent
        if CanonEOSPropertyParser.applyEvents(from: payload, into: &snap) {
            snap.keepOriginalsOnSD = latestCtx.profile.keepOriginalsOnDevice
            controlSnapshots[fingerprint] = snap
            if let updatedBattery = snap.batteryPercent, updatedBattery != previousBattery {
                let status: DeviceConnectionStatus = latestCtx.activeDownloads > 0
                    ? .capturing(activeDownloads: latestCtx.activeDownloads)
                    : .connectedReady
                onStatusChanged?(fingerprint, status, updatedBattery)
            }
            if latestCtx.lastCaptureDestIsHostRAM, let avail = snap.availableShots, avail < 100 {
                _ = try? await transport.execute(
                    opCode: CanonPTPCode.eosPCHDDCapacity,
                    params: [0x0FFF_FFFF, 0x0000_1000, 0x0000_0001],
                    timeout: 3.0
                )
            }
        }
    }

    /// Single unified USB loop per camera:
    /// 0) Yields completely while `triggerRemoteShutter` owns the shutter sequence.
    /// 1) Manages Live View enable/disable transitions without races.
    /// 2) ALWAYS polls `0x9116` (`eosGetEvent`) FIRST and drains every pending capture (`0xC186` / `0xC181`).
    /// 3) ONLY fetches ONE `0x9153` (`eosGetViewFinderData`) frame when no shutter, download, or cooldown is active.
    private func startUnifiedSessionLoop(for fingerprint: String) {
        sessions[fingerprint]?.sessionTask?.cancel()
        sessions[fingerprint]?.sessionTask = Task { @MainActor [weak self] in
            var consecutiveEventErrors = 0
            var consecutiveEVFBusy = 0
            var didAttemptEVFReattach = false
            var fpsFrames = 0
            var fpsWindowStart = Date()

            while !Task.isCancelled {
                guard let self, let ctx = self.sessions[fingerprint] else { break }
                let transport = ctx.transport

                // Step 0: Never contend with triggerRemoteShutter while virtual shutter buttons are pressed.
                if ctx.isTriggeringShutter {
                    try? await Task.sleep(for: .milliseconds(45))
                    continue
                }

                // Step A: Handle Live View state transitions cleanly inside the single loop (zero races!)
                if ctx.wantsLiveView && !ctx.liveViewActiveOnCamera && ctx.pendingCaptures.isEmpty && Date() >= ctx.postCaptureCooldownUntil {
                    do {
                        let activated = try await self.enableLiveViewOnCamera(transport: transport, fingerprint: fingerprint)
                        if activated {
                            self.sessions[fingerprint]?.liveViewActiveOnCamera = true
                            self.sessions[fingerprint]?.cameraReportedEVFOutputDevice = CanonPTPCode.evfOutputPC
                            self.directLiveViewStatusNote = "Visor PTP USB directo · \(ctx.profile.alias)"
                            consecutiveEVFBusy = 0
                            didAttemptEVFReattach = false
                            fpsFrames = 0
                            fpsWindowStart = Date()
                        } else {
                            self.sessions[fingerprint]?.wantsLiveView = false
                            self.isDirectLiveViewStreaming = false
                            self.directLiveViewStatusNote = "La cámara rechazó iniciar Live View (cerrá cualquier menú en la cámara)."
                            ctx.liveViewOnError?("La cámara rechazó iniciar Live View (revisá que no tenga el menú abierto en pantalla).")
                        }
                    } catch {
                        if Task.isCancelled { break }
                        self.sessions[fingerprint]?.wantsLiveView = false
                        self.isDirectLiveViewStreaming = false
                        self.directLiveViewStatusNote = error.localizedDescription
                        ctx.liveViewOnError?(error.localizedDescription)
                    }
                } else if !ctx.wantsLiveView && ctx.liveViewActiveOnCamera && ctx.pendingCaptures.isEmpty {
                    await self.dropMirrorToOpticalViewfinder(transport: transport)
                    self.sessions[fingerprint]?.liveViewActiveOnCamera = false
                    self.sessions[fingerprint]?.cameraReportedEVFOutputDevice = CanonPTPCode.evfOutputOffMirrorDown
                    self.controlSnapshots[fingerprint]?.isMirrorDownOpticalFlashMode = true
                    consecutiveEVFBusy = 0
                    didAttemptEVFReattach = false
                }

                // Step B: ALWAYS poll `0x9116` (`eosGetEvent`) FIRST — catches physical shutter & remote shots immediately!
                var downloadedInThisPass = false
                do {
                    let eventRes = try await transport.execute(opCode: CanonPTPCode.eosGetEvent, timeout: 10.0)
                    consecutiveEventErrors = 0

                    if !eventRes.dataPayload.isEmpty {
                        await self.ingestEventPayload(eventRes.dataPayload, transport: transport, for: fingerprint)
                    }

                    if var latestCtx = self.sessions[fingerprint], !latestCtx.pendingCaptures.isEmpty {
                        let queued = latestCtx.pendingCaptures
                        latestCtx.pendingCaptures.removeAll()
                        self.sessions[fingerprint] = latestCtx

                        let prioritized = CanonUSBPTPCodec.prioritizeAndFilterCaptureEvents(
                            queued,
                            seenHandles: latestCtx.seenHandles,
                            recentRAMFilenames: latestCtx.recentRAMFilenames,
                            now: Date()
                        )

                        if !prioritized.isEmpty {
                            // Pause EVF while downloading AND for a brief cooldown so the second file of RAW+JPG arrives first.
                            self.sessions[fingerprint]?.postCaptureCooldownUntil = Date().addingTimeInterval(0.45)
                            consecutiveEVFBusy = 0
                            didAttemptEVFReattach = false
                            for item in prioritized {
                                if self.sessions[fingerprint]?.seenHandles.contains(item.handle) == true {
                                    continue
                                }
                                self.sessions[fingerprint]?.seenHandles.insert(item.handle)
                                if item.isRAMTransfer {
                                    self.sessions[fingerprint]?.recentRAMFilenames[item.filename.lowercased()] = Date()
                                }
                                await self.downloadAndStage(item: item, for: fingerprint)
                                downloadedInThisPass = true
                            }
                            self.sessions[fingerprint]?.postCaptureCooldownUntil = Date().addingTimeInterval(0.35)
                        }
                    }
                } catch {
                    if Task.isCancelled { break }
                    consecutiveEventErrors += 1
                    if consecutiveEventErrors >= 10 {
                        let profile = ctx.profile
                        self.handlePhysicalDisconnect(for: fingerprint)
                        let stillPlugged = USBHardwareMonitor.scanIOKitImagingDevices().contains {
                            $0.vendorID == profile.usbVendorID && ($0.productID == profile.usbProductID || profile.usbProductID == 0)
                        }
                        if stillPlugged {
                            try? await Task.sleep(for: .milliseconds(400))
                            self.openSession(profile: profile)
                        }
                        break
                    }
                    try? await Task.sleep(for: .milliseconds(200))
                    continue
                }

                // If we just downloaded a photo, poll 0x9116 again right away (60ms) to catch the JPG pair before touching EVF!
                if downloadedInThisPass {
                    try? await Task.sleep(for: .milliseconds(60))
                    continue
                }

                // Step C: Fetch ONE Live View frame ONLY when Live View is active and camera is completely idle.
                guard let latestCtx = self.sessions[fingerprint] else { break }
                if latestCtx.wantsLiveView,
                   latestCtx.liveViewActiveOnCamera,
                   !latestCtx.isTriggeringShutter,
                   latestCtx.activeDownloads == 0,
                   latestCtx.pendingCaptures.isEmpty,
                   Date() >= latestCtx.postCaptureCooldownUntil {
                    // If the camera itself notified via 0x9116 that EVFOutputDevice dropped to 0 after a shot,
                    // re-assert PC EVF (0xD1B0 = 2) once cleanly instead of stalling in Busy/NotReady.
                    if latestCtx.cameraReportedEVFOutputDevice == CanonPTPCode.evfOutputOffMirrorDown && !didAttemptEVFReattach {
                        didAttemptEVFReattach = true
                        if (try? await self.enableLiveViewOnCamera(transport: transport, fingerprint: fingerprint)) == true {
                            self.sessions[fingerprint]?.cameraReportedEVFOutputDevice = CanonPTPCode.evfOutputPC
                            consecutiveEVFBusy = 0
                        }
                        try? await Task.sleep(for: .milliseconds(100))
                        continue
                    }

                    do {
                        let frameRes = try await transport.execute(
                            opCode: CanonPTPCode.eosGetViewFinderData,
                            params: [0x0020_0000, 0, 0],
                            timeout: 4.5
                        )
                        if frameRes.responseCode == CanonPTPCode.responseDeviceBusy
                            || frameRes.responseCode == CanonPTPCode.responseCanonNotReady
                            || frameRes.dataPayload.isEmpty {
                            consecutiveEVFBusy += 1
                            // Busy / NotReady during Live View almost always means physical shutter was pressed:
                            // yield immediately so the next iteration polls 0x9116 first!
                            if consecutiveEVFBusy == 12 && !didAttemptEVFReattach {
                                didAttemptEVFReattach = true
                                if (try? await self.enableLiveViewOnCamera(transport: transport, fingerprint: fingerprint)) == true {
                                    self.sessions[fingerprint]?.cameraReportedEVFOutputDevice = CanonPTPCode.evfOutputPC
                                }
                            } else if consecutiveEVFBusy > 80 {
                                self.sessions[fingerprint]?.wantsLiveView = false
                                self.sessions[fingerprint]?.liveViewActiveOnCamera = false
                                self.isDirectLiveViewStreaming = false
                                self.directLiveViewFPS = 0
                                latestCtx.liveViewOnError?("El visor Live View se pausó (la cámara bajó el espejo o entró en reposo). Pulsá 'Iniciar Vista en Vivo' para reanudar.")
                            }
                            try? await Task.sleep(for: .milliseconds(100))
                            continue
                        }

                        if let cg = await Self.decodeLiveViewCGImage(from: frameRes.dataPayload) {
                            consecutiveEVFBusy = 0
                            didAttemptEVFReattach = false
                            fpsFrames += 1
                            let dt = Date().timeIntervalSince(fpsWindowStart)
                            if dt >= 1.0 {
                                self.directLiveViewFPS = Int(Double(fpsFrames) / dt)
                                fpsFrames = 0
                                fpsWindowStart = Date()
                            }
                            self.sessions[fingerprint]?.liveViewOnFrame?(cg)
                        }
                        try? await Task.sleep(for: .milliseconds(55))
                    } catch {
                        if Task.isCancelled { break }
                        // A single EVF timeout/error during a physical shot MUST NOT crash or kill the session:
                        // enter brief cooldown so the next iteration drains 0x9116 and rescues any pending capture first!
                        self.logger.warning("Transient EVF read hiccup (yielding to 0x9116): \(error.localizedDescription, privacy: .public)")
                        self.sessions[fingerprint]?.postCaptureCooldownUntil = Date().addingTimeInterval(0.6)
                        try? await Task.sleep(for: .milliseconds(120))
                    }
                } else {
                    // Live View OFF or cooling down after capture: poll 0x9116 briskly for instant photo intake.
                    let sleepMs = Date() < latestCtx.postCaptureCooldownUntil ? 75 : 140
                    try? await Task.sleep(for: .milliseconds(sleepMs))
                }
            }
        }
    }

    private func downloadAndStage(item: CanonEOSEventObject, for fingerprint: String) async {
        guard var ctx = sessions[fingerprint] else { return }
        ctx.activeDownloads += 1
        sessions[fingerprint] = ctx
        onStatusChanged?(fingerprint, .capturing(activeDownloads: ctx.activeDownloads), nil)

        let transport = ctx.transport
        let stagingDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PhotoPicCanonDirect/\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: stagingDir, withIntermediateDirectories: true)

        var transferSucceeded = false
        do {
            var fileData = Data()
            if item.fileSize > 0 {
                fileData.reserveCapacity(Int(item.fileSize))
            }

            if item.isRAMTransfer || item.fileSize > 0 {
                // Match libgphoto2 (library.c:4775 & 6954): standard GetPartialObject (0x101B) in 1 MB chunks
                // prevents Canon EOS DIGIC lockups; only fall back to 0x9107 if 0x101B is unsupported (0x2005).
                let chunkSize: UInt32 = 1_048_576
                var offset: UInt32 = 0
                let total = item.fileSize
                var activePartialOp = CanonPTPCode.getPartialObject

                while total == 0 || offset < total {
                    let remaining = total > 0 ? min(chunkSize, total - offset) : chunkSize
                    var chunkRes: PTPBulkResult?
                    for attempt in 0..<4 {
                        if attempt > 0 {
                            try? await Task.sleep(for: .milliseconds(attempt * 120))
                        }
                        if let res = try? await transport.execute(
                            opCode: activePartialOp,
                            params: [item.handle, offset, remaining],
                            timeout: 15.0
                        ) {
                            chunkRes = res
                            if res.responseCode == CanonPTPCode.responseOK {
                                break
                            }
                            if res.responseCode != CanonPTPCode.responseDeviceBusy && res.responseCode != CanonPTPCode.responseCanonNotReady {
                                break
                            }
                        }
                    }

                    if (chunkRes == nil || chunkRes?.responseCode != CanonPTPCode.responseOK) && offset == 0 {
                        let fallbackOp = (activePartialOp == CanonPTPCode.getPartialObject)
                            ? CanonPTPCode.eosGetPartialObject
                            : CanonPTPCode.getPartialObject
                        if let altRes = try? await transport.execute(
                            opCode: fallbackOp,
                            params: [item.handle, offset, remaining],
                            timeout: 15.0
                        ), altRes.responseCode == CanonPTPCode.responseOK {
                            chunkRes = altRes
                            activePartialOp = fallbackOp
                        }
                    }

                    guard let res = chunkRes, res.responseCode == CanonPTPCode.responseOK else {
                        var fullRes = try await transport.execute(opCode: CanonPTPCode.getObject, params: [item.handle], timeout: 25.0)
                        for retryDelay in [150, 250] where fullRes.responseCode == CanonPTPCode.responseDeviceBusy || fullRes.responseCode == CanonPTPCode.responseCanonNotReady {
                            try? await Task.sleep(for: .milliseconds(retryDelay))
                            fullRes = try await transport.execute(opCode: CanonPTPCode.getObject, params: [item.handle], timeout: 25.0)
                        }
                        guard fullRes.responseCode == CanonPTPCode.responseOK else {
                            throw CanonUSBTransportError.ioFailed(String(format: "GetObject error 0x%04X", fullRes.responseCode))
                        }
                        fileData = fullRes.dataPayload
                        break
                    }
                    if res.dataPayload.isEmpty { break }
                    fileData.append(res.dataPayload)
                    offset &+= UInt32(res.dataPayload.count)
                    if total == 0 && UInt32(res.dataPayload.count) < remaining { break }
                }
            } else {
                let fullRes = try await transport.execute(opCode: CanonPTPCode.getObject, params: [item.handle], timeout: 25.0)
                guard fullRes.responseCode == CanonPTPCode.responseOK else {
                    throw CanonUSBTransportError.ioFailed(String(format: "GetObject error 0x%04X", fullRes.responseCode))
                }
                fileData = fullRes.dataPayload
            }

            if !fileData.isEmpty {
                transferSucceeded = true
                let destURL = stagingDir.appendingPathComponent(item.filename)
                try fileData.write(to: destURL, options: .atomic)
                logger.notice("Staged Canon capture \(item.filename, privacy: .public) (\(fileData.count) bytes, RAM=\(item.isRAMTransfer))")
                if let profile = sessions[fingerprint]?.profile {
                    onFileStaged?(destURL, item.filename, profile)
                }
            }
        } catch {
            logger.error("Direct Canon download error for \(item.filename, privacy: .public): \(error.localizedDescription, privacy: .public)")
            onCaptureError?(fingerprint, error.localizedDescription)
        }

        // CRITICAL: ALWAYS close Canon SDRAM transfer handle with 0x9117 (Complete) or 0x9118 (Cancel)
        // so Canon 70D firmware NEVER freezes in permanent "BUSY" state waiting for the host!
        if item.isRAMTransfer {
            let finalOp = transferSucceeded ? CanonPTPCode.eosTransferComplete : CanonPTPCode.eosCancelTransfer
            _ = try? await transport.execute(opCode: finalOp, params: [item.handle], timeout: 4.0)
        }

        try? FileManager.default.removeItem(at: stagingDir)
        if var updatedCtx = sessions[fingerprint] {
            updatedCtx.activeDownloads = max(0, updatedCtx.activeDownloads - 1)
            if item.isRAMTransfer && transferSucceeded {
                updatedCtx.downloadsSinceCapacityRefresh += 1
            }
            let remaining = updatedCtx.activeDownloads
            let shouldRefreshCapacity = updatedCtx.lastCaptureDestIsHostRAM && updatedCtx.downloadsSinceCapacityRefresh >= 5
            if shouldRefreshCapacity {
                updatedCtx.downloadsSinceCapacityRefresh = 0
            }
            sessions[fingerprint] = updatedCtx
            onStatusChanged?(fingerprint, remaining > 0 ? .capturing(activeDownloads: remaining) : .connectedReady, nil)

            if shouldRefreshCapacity {
                _ = try? await transport.execute(
                    opCode: CanonPTPCode.eosPCHDDCapacity,
                    params: [0x0FFF_FFFF, 0x0000_1000, 0x0000_0001],
                    timeout: 3.0
                )
            }
        }
    }

    private func handlePhysicalDisconnect(for fingerprint: String) {
        if activeLiveFingerprint == fingerprint {
            isDirectLiveViewStreaming = false
            directLiveViewFPS = 0
            directLiveViewStatusNote = nil
            activeLiveFingerprint = nil
        }
        controlSnapshots.removeValue(forKey: fingerprint)
        guard let ctx = sessions.removeValue(forKey: fingerprint) else { return }
        ctx.sessionTask?.cancel()
        ctx.transport.close()
        onStatusChanged?(fingerprint, .disconnected(lastSeen: Date()), nil)
    }
}

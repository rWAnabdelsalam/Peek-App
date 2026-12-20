import CoreImage
import CoreImage.CIFilterBuiltins
import CoreTransferable
import Foundation
import SwiftData
import UIKit
import UniformTypeIdentifiers

/// A `.peek` file for ShareLink, AirDrop and WhatsApp.
nonisolated struct PeekExport: Transferable {
    var data: Data
    var name: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .peekProgram) { $0.data }
            .suggestedFileName { $0.name + ".peek" }
    }
}

/// Builds `.peek` files and QR codes from stored events, and imports them back.
enum ShareService {
    static func file(for event: Event) -> PeekFile {
        PeekFile(
            schemaVersion: PeekFile.currentVersion,
            event: .init(name: event.name, timeZone: event.timeZoneID,
                         firstDay: PeekFileCodec.firstDayString(event.context), dayCount: event.dayCount),
            sessions: event.sortedSessions.map {
                .init(id: $0.id, title: $0.title, start: $0.start, end: $0.end, room: $0.room, speakers: $0.speakers,
                      track: $0.track, details: $0.details, sourceText: $0.sourceText)
            }
        )
    }

    static func export(_ event: Event) throws -> PeekExport {
        let safeName = event.name.components(separatedBy: CharacterSet(charactersIn: "/\\:?%*|\"<>")).joined(separator: " ")
        return PeekExport(data: try PeekFileCodec.encode(file(for: event)), name: String(safeName.prefix(60)))
    }

    /// A QR code image for the program, or an error saying it's too big.
    static func qrImage(for event: Event) throws -> UIImage {
        let link = try PeekFileCodec.qrLink(for: file(for: event))
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(link.utf8)
        filter.correctionLevel = "L"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else {
            throw PeekFileError.malformed
        }
        return UIImage(cgImage: cgImage)
    }

    /// Stores a validated file as a new event. Session IDs are new so the same file can be opened twice.
    @discardableResult
    static func importFile(_ file: PeekFile, into service: ScheduleService) throws -> Event {
        guard let timeZone = TimeZone(identifier: file.event.timeZone),
              let context = PeekFileCodec.context(for: file.event, timeZone: timeZone) else { throw PeekFileError.malformed }
        let event = Event(name: file.event.name, context: context)
        service.context.insert(event)
        for info in file.sessions {
            let session = Session(title: info.title, start: info.start, end: info.end, room: info.room, speakers: info.speakers,
                                  track: info.track, details: info.details, sourceText: info.sourceText)
            session.event = event
            service.context.insert(session)
        }
        try service.context.save()
        service.onChange(service.context)
        return event
    }
}

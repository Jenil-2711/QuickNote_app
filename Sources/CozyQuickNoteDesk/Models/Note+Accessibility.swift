import Foundation

extension Note {
    /// How a note is read out by VoiceOver: what it says, then what is special about it.
    var accessibilitySummary: String {
        let flat = Checklist.spoken(plainText).replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
        let body = flat.isEmpty ? "empty note" : (flat.count > 120 ? String(flat.prefix(120)) + "…" : flat)
        var parts = [body]
        if isImportant { parts.append("important") }
        if isCompleted { parts.append("in the archive") }
        parts.append("\(color.label) colour")
        return parts.joined(separator: ", ")
    }
}

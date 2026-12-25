import Foundation
import Combine
import SwiftUI

/// Quản lý lưu trữ cục bộ (UserDefaults + JSON) và trạng thái Macro hiện tại.
@MainActor
final class MacroStore: ObservableObject {
    @Published var profiles: [MacroProfile] = []
    @Published var selectedProfileID: UUID?

    private let storageKey = "tapflow_macro_profiles_v1"

    init() {
        load()
    }

    var selectedProfile: MacroProfile? {
        guard let id = selectedProfileID else { return profiles.first }
        return profiles.first(where: { $0.id == id }) ?? profiles.first
    }

    func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else {
            profiles = MacroProfile.defaultPresets
            selectedProfileID = profiles.first?.id
            return
        }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let decoded = try decoder.decode([MacroProfile].self, from: data)
            profiles = decoded.isEmpty ? MacroProfile.defaultPresets : decoded
            selectedProfileID = profiles.first?.id
        } catch {
            profiles = MacroProfile.defaultPresets
            selectedProfileID = profiles.first?.id
        }
    }

    func save() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(profiles)
            UserDefaults.standard.set(data, forKey: storageKey)
        } catch {
            print("[MacroStore] Lỗi lưu dữ liệu: \(error.localizedDescription)")
        }
    }

    func updateProfile(_ profile: MacroProfile) {
        var updated = profile
        updated.updatedAt = Date()
        if let idx = profiles.firstIndex(where: { $0.id == updated.id }) {
            profiles[idx] = updated
        } else {
            profiles.insert(updated, at: 0)
            selectedProfileID = updated.id
        }
        save()
    }

    func createProfile(name: String = "Macro mới") -> MacroProfile {
        let profile = MacroProfile(
            name: name,
            note: "Kịch bản tùy chỉnh",
            targetURL: "https://example.com",
            steps: [
                MacroStep(
                    label: "Điểm 1",
                    action: .tap,
                    point: NormalizedPoint(x: 0.5, y: 0.5),
                    intervalMs: 400
                )
            ]
        )
        profiles.insert(profile, at: 0)
        selectedProfileID = profile.id
        save()
        return profile
    }

    func duplicateProfile(_ profile: MacroProfile) {
        var copy = profile
        copy.id = UUID()
        copy.name = "\(profile.name) (Bản sao)"
        copy.updatedAt = Date()
        copy.steps = profile.steps.map { step in
            var s = step
            s.id = UUID()
            return s
        }
        profiles.insert(copy, at: 0)
        selectedProfileID = copy.id
        save()
    }

    func deleteProfiles(at offsets: IndexSet) {
        let idsToDelete = offsets.map { profiles[$0].id }
        profiles.remove(atOffsets: offsets)
        if profiles.isEmpty {
            profiles = MacroProfile.defaultPresets
        }
        if let sel = selectedProfileID, idsToDelete.contains(sel) {
            selectedProfileID = profiles.first?.id
        }
        save()
    }

    func exportJSONData(for subset: [MacroProfile]? = nil) throws -> Data {
        let bundle = MacroExportBundle(profiles: subset ?? profiles)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(bundle)
    }

    @discardableResult
    func importJSONData(_ data: Data) throws -> Int {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let imported: [MacroProfile]
        if let bundle = try? decoder.decode(MacroExportBundle.self, from: data) {
            imported = bundle.profiles
        } else if let single = try? decoder.decode(MacroProfile.self, from: data) {
            imported = [single]
        } else {
            imported = try decoder.decode([MacroProfile].self, from: data)
        }

        guard !imported.isEmpty else { return 0 }

        var count = 0
        for var p in imported {
            p.id = UUID()
            p.updatedAt = Date()
            p.steps = p.steps.map { s in
                var sc = s
                sc.id = UUID()
                return sc
            }
            profiles.insert(p, at: 0)
            count += 1
        }
        selectedProfileID = profiles.first?.id
        save()
        return count
    }
}

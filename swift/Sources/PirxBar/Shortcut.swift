import AppKit
import Carbon.HIToolbox

/// Jeden skrót, dwa znaczenia: krótko pisz, przytrzymaj i mów.
@MainActor
final class TapOrHold {
    var tapped: () -> Void = {}
    var holdBegan: () -> Void = {}
    var holdEnded: () -> Void = {}
    /// Dłużej niż zwykłe naciśnięcie, a na tyle krótko, żeby nie zgubić pierwszego słowa.
    var holdAfter = Duration.milliseconds(220)
    private var waiting: Task<Void, Never>?
    private(set) var isDown = false
    private var holds = false

    func down() {
        guard !isDown else { return }
        isDown = true
        waiting = Task { [weak self] in
            guard let self else { return }
            try? await Task.sleep(for: holdAfter)
            guard !Task.isCancelled, isDown else { return }
            holds = true
            holdBegan()
        }
    }

    func up() {
        guard isDown else { return }
        isDown = false
        waiting?.cancel()
        if holds { holdEnded() } else { tapped() }
        holds = false
    }
}

/// Skrót ze spacją działający w każdej aplikacji. System oddaje naciśnięcie
/// i puszczenie, a aplikacja na wierzchu nie dostaje spacji.
@MainActor
final class SpaceKey {
    private let key: TapOrHold
    private let id: UInt32
    // Zapisane raz w init, czytane w deinit.
    nonisolated(unsafe) private var hotKey: EventHotKeyRef?
    nonisolated(unsafe) private var handler: EventHandlerRef?

    /// nil, gdy skrót zajął ktoś inny.
    init?(carbon: Int, id: UInt32 = 1, _ key: TapOrHold) {
        self.key = key
        self.id = id
        let kinds = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        let installed = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            let isDown = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            let owner = Unmanaged<SpaceKey>.fromOpaque(context).takeUnretainedValue()
            // Każdy z naszych skrótów słyszy wszystkie.
            var pressed = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &pressed)
            guard pressed.id == MainActor.assumeIsolated({ owner.id }) else { return OSStatus(eventNotHandledErr) }
            // Zdarzenia aplikacji przychodzą na głównym wątku.
            MainActor.assumeIsolated { isDown ? owner.key.down() : owner.key.up() }
            return noErr
        }, 2, kinds, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard installed == noErr, RegisterEventHotKey(
            UInt32(kVK_Space), UInt32(carbon), EventHotKeyID(signature: 0x534B_5946, id: id),
            GetApplicationEventTarget(), 0, &hotKey
        ) == noErr else { return nil }
    }

    deinit {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let handler { RemoveEventHandler(handler) }
    }
}

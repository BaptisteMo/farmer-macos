import Foundation
import CoreGraphics

final class MouseBindingManager {
    static let shared = MouseBindingManager()

    private var tap: CFMachPort?
    private var src: CFRunLoopSource?
    private var thread: Thread?

    private var lastFireTime: CFAbsoluteTime = 0
    private var lastButton: Int = -1
    private let debounce: CFTimeInterval = 0.12 // 120 ms

    func start() {
        stop()
        // print("MouseBindingManager.start()")
        let t = Thread { [weak self] in
            guard let self else { return }
            // print("MouseBinding thread started")

            let mask: CGEventMask = (1 << CGEventType.otherMouseDown.rawValue)

            let cb: CGEventTapCallBack = { proxy, type, e, userInfo in
                guard let `self` = Unmanaged<MouseBindingManager>.fromOpaque(userInfo!).takeUnretainedValue() as MouseBindingManager? else {
                    return Unmanaged.passUnretained(e)
                }

                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    if let tap = self.tap { CGEvent.tapEnable(tap: tap, enable: true) }
                    return Unmanaged.passUnretained(e)
                }

                if type != .otherMouseDown {
                    return Unmanaged.passUnretained(e)
                }

                let btn = Int(e.getIntegerValueField(.mouseEventButtonNumber))

                let now = CFAbsoluteTimeGetCurrent()
                if btn == self.lastButton && (now - self.lastFireTime) < self.debounce {
                    return Unmanaged.passUnretained(e)
                }
                self.lastButton = btn
                self.lastFireTime = now

                let s = Settings.shared
                if let b1 = s.mouseButton1, btn == b1 {
                    DispatchQueue.main.async { AppCycler.shared.cycleToNext() }
                } else if let b2 = s.mouseButton2, btn == b2 {
                    DispatchQueue.main.async { AppCycler.shared.cycleToPrevious() }
                }

                return Unmanaged.passUnretained(e)
            }

            let userInfo = Unmanaged.passUnretained(self).toOpaque()
            if let tap = CGEvent.tapCreate(tap: .cghidEventTap,
                                           place: .headInsertEventTap,
                                           options: .defaultTap,
                                           eventsOfInterest: mask,
                                           callback: cb,
                                           userInfo: userInfo) {
                self.tap = tap
                self.src = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
                CFRunLoopAddSource(CFRunLoopGetCurrent(), self.src, .commonModes)
                CGEvent.tapEnable(tap: tap, enable: true)
                // print("Mouse tap created OK (HID)")
                CFRunLoopRun()
            } else {
                // print("MouseBindingManager: FAILED to create event tap (Input Monitoring?).")
            }
        }

        t.qualityOfService = .userInteractive
        t.start()
        thread = t
    }

    func stop() {
        if let tap = tap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let src = src { CFRunLoopRemoveSource(CFRunLoopGetCurrent(), src, .commonModes) }
        tap = nil; src = nil; thread = nil
        lastButton = -1; lastFireTime = 0
    }
}

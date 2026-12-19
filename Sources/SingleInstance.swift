import AppKit

@MainActor
enum SingleInstance {
    private static let identifier = "com.bfr0nz.ImageCombobulator"
    private static let reopen = Notification.Name(identifier + ".reopen")

    static func start() {
        // Atomic even if two copies start together. Leave the descriptor open
        // for the process lifetime so macOS releases the lock on any exit.
        let lock = URL.applicationSupportDirectory.appendingPathComponent(identifier + ".lock")
        let descriptor = open(lock.path, O_CREAT | O_RDWR | O_EXLOCK | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard descriptor >= 0 else {
            let code = errno
            if code == EWOULDBLOCK {
                let existing = NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
                    .first { $0.processIdentifier != getpid() && !$0.isTerminated }
                if let existing {
                    NSApplication.shared.yieldActivation(to: existing)
                    existing.activate(options: [.activateAllWindows])
                }
                DistributedNotificationCenter.default().postNotificationName(
                    reopen, object: nil, userInfo: nil, deliverImmediately: true)
                exit(EXIT_SUCCESS)
            }
            let alert = NSAlert(error: NSError(domain: NSPOSIXErrorDomain, code: Int(code)))
            alert.messageText = "ImageCombobulator couldn’t lock its session."
            alert.runModal()
            exit(EXIT_FAILURE)
        }

        _ = DistributedNotificationCenter.default().addObserver(
            forName: reopen, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                NSApp.unhide(nil)
                let window = NSApp.windows.first { $0.canBecomeMain }
                window?.deminiaturize(nil)
                window?.makeKeyAndOrderFront(nil)
                NSApp.activate()
            }
        }
    }
}

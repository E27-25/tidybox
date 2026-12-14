import Foundation

/// Calls back when something is added to, removed from or renamed in a folder.
final class FolderWatcher {
    private let fd: Int32
    private var source: DispatchSourceFileSystemObject?

    init?(url: URL, onChange: @escaping () -> Void) {
        fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return nil }
        let src = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd, eventMask: [.write, .rename, .delete], queue: .main)
        src.setEventHandler(handler: onChange)
        let descriptor = fd
        src.setCancelHandler { close(descriptor) }
        src.resume()
        source = src
    }

    deinit {
        source?.cancel()
    }
}

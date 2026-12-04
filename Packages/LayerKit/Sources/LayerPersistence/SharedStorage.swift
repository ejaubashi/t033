#if os(iOS)
  import Foundation
  import LayerCore

  public enum SharedStorage {
    public static func databaseURL(appGroupIdentifier: String) throws -> URL {
      guard
        let container = FileManager.default.containerURL(
          forSecurityApplicationGroupIdentifier: appGroupIdentifier)
      else {
        throw LayerError.storageUnavailable
      }
      var directory = container.appendingPathComponent("Layer", isDirectory: true)
      try FileManager.default.createDirectory(
        at: directory, withIntermediateDirectories: true,
        attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
      try FileManager.default.setAttributes(
        [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
        ofItemAtPath: directory.path)
      var resources = URLResourceValues()
      resources.isExcludedFromBackup = true
      try directory.setResourceValues(resources)
      return directory.appendingPathComponent("layer.sqlite")
    }
  }
#endif

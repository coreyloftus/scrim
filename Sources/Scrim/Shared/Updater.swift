import AppKit

enum Updater {
    private enum CheckResult {
        case upToDate
        case gitUpdateAvailable(behind: Int)
        case releaseAvailable(version: String, url: URL)
        case failed(String)
    }

    private static let git = "/usr/bin/git"
    private static let latestReleaseAPI = URL(string: "https://api.github.com/repos/coreyloftus/scrim/releases/latest")!
    private static let releasesPage = URL(string: "https://github.com/coreyloftus/scrim/releases")!

    static func checkForUpdates() {
        DispatchQueue.global(qos: .userInitiated).async {
            let result = check()
            DispatchQueue.main.async { present(result) }
        }
    }

    private static func repoURL() -> URL? {
        var dir = URL(fileURLWithPath: Bundle.main.bundlePath).deletingLastPathComponent()
        let fm = FileManager.default
        for _ in 0..<2 {
            let hasGit = fm.fileExists(atPath: dir.appendingPathComponent(".git").path)
            let hasBuild = fm.fileExists(atPath: dir.appendingPathComponent("build.sh").path)
            if hasGit && hasBuild { return dir }
            dir.deleteLastPathComponent()
        }
        return nil
    }

    private static func check() -> CheckResult {
        if let repo = repoURL() {
            return checkGit(repo: repo)
        }
        return checkGitHubRelease()
    }

    private static func checkGit(repo: URL) -> CheckResult {
        let fetch = run(git, ["fetch", "--quiet"], cwd: repo)
        if fetch.status != 0 {
            return .failed("Couldn't reach GitHub to check for updates.\n\n\(fetch.output)")
        }

        let local = run(git, ["rev-parse", "HEAD"], cwd: repo)
        let remote = run(git, ["rev-parse", "@{u}"], cwd: repo)
        guard local.status == 0, remote.status == 0 else {
            return .failed("Couldn't determine the latest version.\n\n\(remote.output)")
        }
        if local.output == remote.output { return .upToDate }

        let behind = Int(run(git, ["rev-list", "--count", "HEAD..@{u}"], cwd: repo).output) ?? 0
        return .gitUpdateAvailable(behind: behind)
    }

    private static func checkGitHubRelease() -> CheckResult {
        var request = URLRequest(url: latestReleaseAPI, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Scrim/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        let semaphore = DispatchSemaphore(value: 0)
        var outcome: CheckResult = .failed("Timed out checking GitHub releases.")

        URLSession.shared.dataTask(with: request) { data, response, error in
            defer { semaphore.signal() }
            if let error {
                outcome = .failed("Couldn't reach GitHub to check for updates.\n\n\(error.localizedDescription)")
                return
            }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200, let data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = json["tag_name"] as? String else {
                outcome = .failed("GitHub returned status \(status) while checking for releases.")
                return
            }
            let latest = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
            if latest.compare(currentVersion, options: .numeric) == .orderedDescending {
                let url = (json["html_url"] as? String).flatMap(URL.init(string:)) ?? releasesPage
                outcome = .releaseAvailable(version: latest, url: url)
            } else {
                outcome = .upToDate
            }
        }.resume()

        semaphore.wait()
        return outcome
    }

    private static func present(_ result: CheckResult) {
        switch result {
        case .upToDate:
            info("You're up to date", "Scrim \(currentVersion) is the latest version.")

        case .gitUpdateAvailable(let behind):
            let commits = behind == 1 ? "1 new commit is" : "\(behind) new commits are"
            let alert = NSAlert()
            alert.messageText = "An update is available"
            alert.informativeText = "\(commits) available. Scrim will pull the latest changes, rebuild, and relaunch."
            alert.addButton(withTitle: "Update & Relaunch")
            alert.addButton(withTitle: "Later")
            NSApp.activate(ignoringOtherApps: true)
            if alert.runModal() == .alertFirstButtonReturn, let repo = repoURL() {
                performUpdate(repo: repo)
            }

        case .releaseAvailable(let version, let url):
            let alert = NSAlert()
            alert.messageText = "Scrim \(version) is available"
            alert.informativeText = "You are running Scrim \(currentVersion). Open the release page or pull and run ./install.sh from the scrim repository."
            alert.addButton(withTitle: "Open Release Page")
            alert.addButton(withTitle: "Later")
            NSApp.activate(ignoringOtherApps: true)
            if alert.runModal() == .alertFirstButtonReturn {
                NSWorkspace.shared.open(url)
            }

        case .failed(let message):
            warn("Couldn't check for updates", message)
        }
    }

    private static func performUpdate(repo: URL) {
        DispatchQueue.global(qos: .userInitiated).async {
            let pull = run(git, ["pull", "--ff-only", "--quiet"], cwd: repo)
            if pull.status != 0 {
                DispatchQueue.main.async {
                    warn("Update failed",
                         "Couldn't pull the latest changes — you may have local edits in the checkout.\n\n\(pull.output)")
                }
                return
            }

            let script = repo.appendingPathComponent("build.sh").path
            let build = run("/bin/bash", [script], cwd: repo)
            if build.status != 0 {
                DispatchQueue.main.async {
                    warn("Rebuild failed",
                         "The latest changes were pulled, but rebuilding Scrim failed.\n\n\(build.output)")
                }
                return
            }

            DispatchQueue.main.async { relaunch() }
        }
    }

    private static func relaunch() {
        let bundlePath = Bundle.main.bundlePath
        let pid = ProcessInfo.processInfo.processIdentifier
        let waitAndOpen = "while kill -0 \(pid) 2>/dev/null; do sleep 0.2; done; /usr/bin/open \"\(bundlePath)\""

        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", waitAndOpen]
        try? task.run()

        NSApp.terminate(nil)
    }

    private static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    }

    private static func run(_ launchPath: String, _ args: [String], cwd: URL? = nil) -> (status: Int32, output: String) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: launchPath)
        proc.arguments = args
        if let cwd { proc.currentDirectoryURL = cwd }
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = pipe
        do {
            try proc.run()
        } catch {
            return (-1, error.localizedDescription)
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        let output = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return (proc.terminationStatus, output)
    }

    private static func info(_ title: String, _ message: String) {
        alert(title, message, style: .informational)
    }

    private static func warn(_ title: String, _ message: String) {
        alert(title, message, style: .warning)
    }

    private static func alert(_ title: String, _ message: String, style: NSAlert.Style) {
        let alert = NSAlert()
        alert.alertStyle = style
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}

import Foundation

// MARK: - 日志存储管理器
/// 负责日志的存储、查询和管理
public class SJLoggerStorage {
    /// 单例
    public static let shared = SJLoggerStorage()
    
    /// 存储的日志列表
    private var logs: [SJLoggerModel] = []
    
    /// 线程安全队列
    private let queue = DispatchQueue(label: "com.sjlogger.storage", attributes: .concurrent)
    
    /// 日志更新通知
    public static let logsDidUpdateNotification = Notification.Name("SJLoggerLogsDidUpdate")
    
    /// 落盘节流工作项
    private var persistWorkItem: DispatchWorkItem?

    static let countKey = "SJLoggerLogCount"
    static let changedIDKey = "SJLoggerChangedID"

    private init() {}

    /// 在写入所在的 barrier 内取值，通知只携带轻量信息，避免为刷新徽章复制整份日志。
    private func notifyUpdate(id: String? = nil) {
        let count = logs.count
        DispatchQueue.main.async {
            var info: [String: Any] = [Self.countKey: count]
            info[Self.changedIDKey] = id
            NotificationCenter.default.post(name: Self.logsDidUpdateNotification, object: nil, userInfo: info)
        }
    }

    func getLogCount(completion: @escaping (Int) -> Void) {
        queue.async {
            let count = self.logs.count
            DispatchQueue.main.async { completion(count) }
        }
    }

    // MARK: - 添加日志
    /// 添加新日志
    public func addLog(_ log: SJLoggerModel) {
        queue.async(flags: .barrier) { [weak self] in
            guard let self = self else { return }
            
            let storedLog = log.snapshot()
            self.logs.insert(storedLog, at: 0) // 最新的在前面
            
            // 检查是否超过最大数量
            let maxCount = max(1, SJLoggerConfig.shared.maxLogCount)
            if self.logs.count > maxCount {
                self.logs.removeLast(self.logs.count - maxCount)
            }
            
            self.schedulePersist()
            self.notifyUpdate(id: storedLog.id)
            
            // 打印到控制台
            if SJLoggerConfig.shared.printToConsole {
                print(storedLog.generateLogText())
            }
        }
    }
    
    /// 更新日志
    public func updateLog(_ log: SJLoggerModel) {
        queue.async(flags: .barrier) { [weak self] in
            guard let self = self else { return }
            
            if let index = self.logs.firstIndex(where: { $0.id == log.id }) {
                self.logs[index] = log.snapshot()
                self.schedulePersist()
                self.notifyUpdate(id: log.id)
            }
        }
    }

    /// 在存储队列内原子更新日志，避免网络回调与 UI 并发读写同一模型。
    func updateLog(byId id: String, mutate: @escaping (SJLoggerModel) -> Void) {
        queue.async(flags: .barrier) { [weak self] in
            guard let self = self,
                  let index = self.logs.firstIndex(where: { $0.id == id }) else { return }

            let updatedLog = self.logs[index].snapshot()
            mutate(updatedLog)
            self.logs[index] = updatedLog
            self.schedulePersist()
            self.notifyUpdate(id: id)
        }
    }
    
    // MARK: - 查询日志
    /// 获取所有日志
    public func getAllLogs(completion: @escaping ([SJLoggerModel]) -> Void) {
        queue.async { [weak self] in
            guard let self = self else {
                DispatchQueue.main.async { completion([]) }
                return
            }
            
            let logs = self.logs.map { $0.snapshot() }
            DispatchQueue.main.async {
                completion(logs)
            }
        }
    }
    
    /// 根据ID获取日志
    public func getLog(byId id: String, completion: @escaping (SJLoggerModel?) -> Void) {
        queue.async { [weak self] in
            guard let self = self else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            
            let log = self.logs.first { $0.id == id }?.snapshot()
            DispatchQueue.main.async {
                completion(log)
            }
        }
    }
    
    /// 搜索日志
    public func searchLogs(keyword: String, completion: @escaping ([SJLoggerModel]) -> Void) {
        queue.async { [weak self] in
            guard let self = self else {
                DispatchQueue.main.async { completion([]) }
                return
            }
            
            let keyword = keyword.lowercased()
            let filtered = self.logs.filter { log in
                log.url.lowercased().contains(keyword) ||
                log.method?.rawValue.lowercased().contains(keyword) == true ||
                log.requestBodyString?.lowercased().contains(keyword) == true ||
                log.responseBodyString?.lowercased().contains(keyword) == true
            }.map { $0.snapshot() }
            
            DispatchQueue.main.async {
                completion(filtered)
            }
        }
    }
    
    /// 按类型过滤日志
    public func filterLogs(byType type: SJLogType, completion: @escaping ([SJLoggerModel]) -> Void) {
        queue.async { [weak self] in
            guard let self = self else {
                DispatchQueue.main.async { completion([]) }
                return
            }
            
            let filtered = self.logs.filter { $0.type == type }.map { $0.snapshot() }
            DispatchQueue.main.async {
                completion(filtered)
            }
        }
    }
    
    /// 按状态码过滤日志
    public func filterLogs(byStatusCode code: Int, completion: @escaping ([SJLoggerModel]) -> Void) {
        queue.async { [weak self] in
            guard let self = self else {
                DispatchQueue.main.async { completion([]) }
                return
            }
            
            let filtered = self.logs.filter { $0.statusCode == code }.map { $0.snapshot() }
            DispatchQueue.main.async {
                completion(filtered)
            }
        }
    }
    
    /// 获取失败的请求
    public func getFailedLogs(completion: @escaping ([SJLoggerModel]) -> Void) {
        queue.async { [weak self] in
            guard let self = self else {
                DispatchQueue.main.async { completion([]) }
                return
            }
            
            let filtered = self.logs.filter { $0.isFailure }.map { $0.snapshot() }
            DispatchQueue.main.async {
                completion(filtered)
            }
        }
    }
    
    // MARK: - 清除日志
    /// 清除当前内存中的日志，不修改磁盘上的持久化日志
    public func clearCurrentLogs() {
        queue.async(flags: .barrier) { [weak self] in
            guard let self = self else { return }
            
            self.logs.removeAll()
            self.notifyUpdate()
        }
    }
    
    /// 清除所有日志
    public func clearAllLogs() {
        queue.async(flags: .barrier) { [weak self] in
            guard let self = self else { return }
            
            self.logs.removeAll()
            self.removePersistedFile()
            self.notifyUpdate()
        }
    }
    
    /// 清除指定日志
    public func removeLog(byId id: String) {
        queue.async(flags: .barrier) { [weak self] in
            guard let self = self else { return }
            
            self.logs.removeAll { $0.id == id }
            self.schedulePersist()
            self.notifyUpdate(id: id)
        }
    }
    
    // MARK: - 导出日志
    /// 导出所有日志为文本
    public func exportLogsAsText(completion: @escaping (String) -> Void) {
        queue.async { [weak self] in
            guard let self = self else {
                DispatchQueue.main.async { completion("") }
                return
            }
            
            var text = "SJLogger Export - \(Date())\n"
            text += "Total Logs: \(self.logs.count)\n"
            text += "==========================================\n\n"
            
            for log in self.logs.reversed() {
                text += log.generateLogText()
                text += "\n"
            }
            
            DispatchQueue.main.async {
                completion(text)
            }
        }
    }
    
    /// 获取磁盘上的持久化日志
    public func getPersistedLogs(completion: @escaping ([SJLoggerModel]) -> Void) {
        queue.async { [weak self] in
            let logs = self?.persistFileURL.map(Self.readPersistedLogs) ?? []
            DispatchQueue.main.async {
                completion(logs)
            }
        }
    }
    
    /// 导出磁盘上的持久化日志为文本
    public func exportPersistedLogsAsText(completion: @escaping (String) -> Void) {
        getPersistedLogs { logs in
            guard !logs.isEmpty else {
                completion("")
                return
            }
            completion(Self.exportText(for: logs, title: "SJLogger 持久化日志导出"))
        }
    }
    
    /// 导出指定日志为文本
    public func exportLog(byId id: String, completion: @escaping (String?) -> Void) {
        queue.async { [weak self] in
            guard let self = self else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            
            let log = self.logs.first { $0.id == id }
            let text = log?.generateLogText()
            
            DispatchQueue.main.async {
                completion(text)
            }
        }
    }
    
    private static func exportText(for logs: [SJLoggerModel], title: String) -> String {
        var text = "========== \(title) ==========\n"
        text += "导出时间: \(Date())\n"
        text += "日志数量: \(logs.count)\n"
        text += "========================================\n\n"
        
        for (index, log) in logs.enumerated() {
            text += "[\(index + 1)/\(logs.count)]\n"
            text += log.generateLogText()
            text += "\n========================================\n\n"
        }
        
        return text
    }
    
    // MARK: - 统计信息
    /// 获取日志统计信息
    public func getStatistics(completion: @escaping ([String: Any]) -> Void) {
        queue.async { [weak self] in
            guard let self = self else {
                DispatchQueue.main.async { completion([:]) }
                return
            }
            
            let summary = SJLogSummary(self.logs)
            var typeCount: [String: Int] = [:]
            for log in self.logs {
                let key = log.type.rawValue
                typeCount[key, default: 0] += 1
            }
            
            let stats: [String: Any] = [
                "total": self.logs.count,
                "success": summary.success,
                "failed": summary.failed,
                "cancelled": summary.cancelled,
                "totalSize": summary.totalSize,
                "typeCount": typeCount
            ]
            
            DispatchQueue.main.async {
                completion(stats)
            }
        }
    }
    
    // MARK: - 接口分组
    /// 按接口路径(path)聚合分组
    public func getEndpointGroups(completion: @escaping ([SJEndpointGroup]) -> Void) {
        queue.async { [weak self] in
            guard let self = self else {
                DispatchQueue.main.async { completion([]) }
                return
            }
            let groups = SJEndpointGroup.build(from: self.logs)
            DispatchQueue.main.async { completion(groups) }
        }
    }
    
    /// 获取指定接口路径下的所有日志
    public func getLogs(forPath path: String, completion: @escaping ([SJLoggerModel]) -> Void) {
        queue.async { [weak self] in
            guard let self = self else {
                DispatchQueue.main.async { completion([]) }
                return
            }
            let filtered = self.logs.filter { $0.path == path }.map { $0.snapshot() }
            DispatchQueue.main.async { completion(filtered) }
        }
    }
    
    // MARK: - 高级查询
    /// 按组合条件筛选日志
    public func query(_ criteria: SJLogQuery, completion: @escaping ([SJLoggerModel]) -> Void) {
        queue.async { [weak self] in
            guard let self = self else {
                DispatchQueue.main.async { completion([]) }
                return
            }
            let filtered = criteria.apply(to: self.logs).map { $0.snapshot() }
            DispatchQueue.main.async { completion(filtered) }
        }
    }
    
    // MARK: - 持久化（磁盘）
    
    /// 持久化文件URL
    private var persistFileURL: URL? {
        let fm = FileManager.default
        guard let dir = fm.urls(for: .cachesDirectory, in: .userDomainMask).first else { return nil }
        let folder = dir.appendingPathComponent("SJLogger", isDirectory: true)
        if !fm.fileExists(atPath: folder.path) {
            try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        return folder.appendingPathComponent("logs.json")
    }
    
    /// 首次变更开启 0.8 秒窗口，期间的变更并入同一次写盘，持续流量不会推迟截止时间。
    private func schedulePersist() {
        guard SJLoggerConfig.shared.persistLogs, persistWorkItem == nil else { return }
        let work = DispatchWorkItem(flags: .barrier) { [weak self] in
            guard let self = self else { return }
            self.persistWorkItem = nil
            guard SJLoggerConfig.shared.persistLogs, !self.logs.isEmpty, let url = self.persistFileURL else { return }
            autoreleasepool {
                do {
                    let data = try Self.encodedSnapshotForPersistence(
                        self.logs, maxBytes: SJLoggerConfig.shared.maxPersistedLogFileSize
                    ) {
                        Self.readPersistedLogs(from: url)
                    }
                    try data.write(to: url, options: .atomic)
                } catch {
                    // 持久化失败时静默忽略，不影响主流程
                }
            }
        }
        persistWorkItem = work
        queue.asyncAfter(deadline: .now() + 0.8, execute: work)
    }

    private static func readPersistedLogs(from url: URL) -> [SJLoggerModel] {
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return [] }
        return (try? JSONDecoder().decode([SJLoggerModel].self, from: data)) ?? []
    }

    /// 按新到旧逐条编码。遇到第一条放不下的日志即停止，保持原来的前缀裁剪规则。
    static func encodedSnapshotForPersistence(
        _ logs: [SJLoggerModel], maxBytes: Int, loadHistory: () -> [SJLoggerModel]
    ) throws -> Data {
        let encoder = JSONEncoder()
        let limit = maxBytes > 0 ? maxBytes : Int.max
        var data = Data("[".utf8)

        func append(_ log: SJLoggerModel) throws -> Bool {
            let needsComma = data.count > 1
            // 预留分隔符和右括号。Base64 每 4 字节最多容纳 3 字节原文，
            // 超大请求体即使不计其他字段也放不下时，直接跳过编码。
            let remaining = limit - data.count - (needsComma ? 2 : 1)
            let bodyBudget = remaining / 4 * 3
            guard remaining > 0,
                  (log.requestBody?.count ?? 0) + (log.responseBody?.count ?? 0) <= bodyBudget else {
                return false
            }
            return try autoreleasepool {
                let record = try encoder.encode(log)
                guard record.count <= remaining else { return false }
                if needsComma { data.append(UInt8(ascii: ",")) }
                data.append(record)
                return true
            }
        }

        for log in logs {
            guard try append(log) else {
                data.append(UInt8(ascii: "]"))
                return data
            }
        }
        // 当前日志已经占满文件时，无需读取和解码旧文件。
        if data.count + 1 < limit {
            let currentIDs = Set(logs.map { $0.id })
            for log in loadHistory() where !currentIDs.contains(log.id) {
                guard try append(log) else { break }
            }
        }
        data.append(UInt8(ascii: "]"))
        return data
    }

    /// 清空磁盘上的持久化文件
    public func clearPersistedLogs() {
        queue.async(flags: .barrier) { [weak self] in
            self?.removePersistedFile()
        }
    }

    /// 与写盘任务共用同一 barrier 队列，清空后不会合并上一次的历史文件。
    private func removePersistedFile() {
        persistWorkItem?.cancel()
        persistWorkItem = nil
        guard let url = persistFileURL else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

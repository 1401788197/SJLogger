# SJLogger 技术实现说明

## 核心技术

### 1. URLProtocol 拦截机制

SJLogger 使用 `URLProtocol` 作为核心拦截技术：

```swift
public class SJURLProtocol: URLProtocol {
    // 判断是否需要处理该请求
    public override class func canInit(with request: URLRequest) -> Bool
    
    // 开始加载请求
    public override func startLoading()
    
    // 停止加载
    public override func stopLoading()
}
```

**优点**：
- Apple官方提供的API，稳定可靠
- 可以拦截所有基于URLSession的请求
- 可以修改请求和响应

**限制**：
- 只能拦截URLSession的请求
- 需要注册到URLSessionConfiguration中

### 2. Method Swizzling 自动注入

为了解决第三方SDK使用自定义URLSessionConfiguration的问题，SJLogger 使用 Method Swizzling 技术：

```swift
class SJURLSessionSwizzler {
    func swizzle() {
        // 交换 URLSessionConfiguration.default 的实现
        swizzleMethod(
            class: URLSessionConfiguration.self,
            original: #selector(getter: URLSessionConfiguration.default),
            swizzled: #selector(URLSessionConfiguration.sj_default)
        )
    }
}

extension URLSessionConfiguration {
    @objc class var sj_default: URLSessionConfiguration {
        let configuration = self.sj_default // 调用原始方法
        configuration.sj_injectProtocol()   // 注入SJURLProtocol
        return configuration
    }
}
```

**工作原理**：
1. 启动时交换 `URLSessionConfiguration.default` 和 `URLSessionConfiguration.ephemeral` 的实现
2. 当任何代码（包括第三方SDK）调用这些方法时，会自动执行我们的实现
3. 我们的实现会调用原始方法获取配置，然后自动注入 `SJURLProtocol`
4. 这样所有使用默认配置的URLSession都会被自动拦截

**优点**：
- 零侵入，无需修改第三方库代码
- 自动拦截所有使用默认配置的请求
- 对开发者透明

**注意事项**：
- Method Swizzling 需要谨慎使用
- 仅在Debug模式下使用
- 停止时会恢复原始实现

### 3. WebSocket 日志记录

提供简单的 API 记录 WebSocket 事件：

```swift
public extension SJLogger {
    static func logWebSocket(url: String, event: SJWebSocketEvent) {
        // 检查配置开关
        guard SJLoggerConfig.shared.enableWebSocketLog else { return }
        
        // 根据事件类型记录日志
        switch event {
        case .connected(let headers):
            // 记录连接事件
        case .text(let message):
            // 记录文本消息
        // ... 其他事件
        }
    }
}
```

**支持的事件类型**：
- 连接建立/断开
- 文本/二进制消息
- 错误和状态变化
- Ping/Pong 心跳

### 4. 线程安全设计

使用 GCD 的 Concurrent Queue + Barrier 实现线程安全：

```swift
public class SJLoggerStorage {
    private let queue = DispatchQueue(label: "com.sjlogger.storage", attributes: .concurrent)
    
    // 读操作：并发执行
    public func getAllLogs(completion: @escaping ([SJLoggerModel]) -> Void) {
        queue.async {
            let logs = self.logs
            DispatchQueue.main.async {
                completion(logs)
            }
        }
    }
    
    // 写操作：使用barrier确保独占访问
    public func addLog(_ log: SJLoggerModel) {
        queue.async(flags: .barrier) {
            self.logs.insert(log, at: 0)
        }
    }
}
```

**优点**：
- 读操作可以并发执行，提高性能
- 写操作使用barrier确保数据一致性
- 避免死锁和竞态条件

### 5. UI层设计

#### 悬浮窗实现

```swift
class SJFloatingWindow: UIView {
    // 拖动手势
    private var panGesture: UIPanGestureRecognizer!
    
    // 吸附到边缘
    private func snapToEdge() {
        // 计算最近的边缘并吸附
    }
}
```

**特性**：
- 可拖动
- 自动吸附到屏幕边缘
- 显示未读日志数量徽章
- 延迟显示避免启动冲突

#### 日志列表

- 使用 `UITableView` 展示日志列表
- 支持搜索、过滤、排序
- 左滑删除和分享
- 实时更新（通过NotificationCenter）

#### 日志详情

- 使用 `UIScrollView` + `UIStackView` 动态布局
- 支持复制单个字段
- 支持分享完整日志

## 性能优化

### 1. 内存管理

- 限制最大日志数量（默认1000条）
- 限制响应体大小（默认1MB）
- 超过限制自动丢弃旧数据

### 2. 异步处理

- 所有日志操作都在后台队列执行
- UI更新在主线程执行
- 避免阻塞主线程

### 3. 数据压缩

- 响应体超过配置上限后不再缓存，并立即释放已缓存数据
- 二进制数据转换为十六进制字符串

## 安全考虑

### 1. 敏感信息

- 支持URL过滤，可以忽略包含敏感信息的请求
- 建议仅在Debug模式使用
- 支持日志持久化，默认写入 Caches；分享或提交日志前需检查敏感信息

### 2. 内存安全

- 使用 `weak self` 避免循环引用
- 及时释放不需要的资源
- 限制内存占用

## 兼容性

### 系统要求

- iOS 15.0+（主要功能）

### 第三方库兼容性

已测试兼容：
- ✅ Moya/RxSwift
- ✅ Alamofire
- ✅ AFNetworking
- ✅ 原生 URLSession

理论上兼容所有基于 URLSession 的网络库。

## 已知限制

1. **无法拦截 CFNetwork 直接调用**：如果第三方库直接使用 CFNetwork API，无法拦截
2. **WebSocket 需接入**：Core 提供手动事件记录，Starscream 可通过可选子库代理；其他 WebSocket 库不会自动采集消息
3. **上传进度**：暂不支持显示上传进度
4. **下载进度**：暂不支持显示下载进度

## 未来计划

- [ ] 支持请求/响应修改（Mock功能）
- [ ] 支持请求重放
- [ ] 支持性能分析图表
- [ ] 支持 gRPC 请求监控

## 取消分类与终态保护（2026-11-24）

- 取消仅匹配 `NSURLErrorDomain` + `NSURLErrorCancelled`；相同数值的其他错误域仍按失败处理。取消优先于已经收到的 HTTP 状态，保留原始响应与错误用于诊断。
- 模型新增可选的 `errorDomain`、`errorCode`、`cancellationSource`，快照、Codable 和导出保留这些字段，兼容旧日志缺省字段。
- `finishCurrentLog` 在锁内认领日志终态，并且只允许一次写回。完成结果先排入存储队列，再通知外层 client，避免外层回调重入 `stopLoading()` 时将成功覆盖为取消。
- `stopLoading` 在取消底层任务之前记录取消来源；停止后抑制后续数据/完成回调。重定向继续分别记录原始跳转与目标请求。
- 本次调整只影响日志分类和记录时序，不改动宿主 App 的页面取消逻辑或日志页面展示方式。

验证：Xcode 26.6，iPhone 17 Pro / iOS 26.5 模拟器，完整 XCTest 共 46 项全部通过（新增 5 项），`git diff --check` 通过。覆盖取消与其他错误域的区分、筛选/统计/HAR、快照与旧格式解码、中性 UI、完成回调重入停止、响应期间主动取消，以及既有重定向流程。未进行宿主 Coolfly App 真机联调。

```sh
xcodebuild test -workspace Example/SJLogger.xcworkspace -scheme SJLogger-Example \
  -destination 'platform=iOS Simulator,id=141A1EAB-A94C-4362-9B06-55B2245251B5' \
  -derivedDataPath /tmp/sjlogger-cancellation-build \
  -resultBundlePath /tmp/sjlogger-cancellation-tests.xcresult CODE_SIGNING_ALLOWED=NO
```

## 日志持久化内存优化（2026-12-15）

旧实现每次超限只删除最旧一条，再编码整个剩余数组。待丢弃的日志越多，同一批请求体和响应体就会被重复编码越多次。

- 现在按从新到旧的顺序逐条编码，计入 JSON 数组括号、逗号和实际编码字节数。第一条放不下时即停止，保留最新的连续记录。若仅正文的 Base64 大小已超出剩余空间，则直接停止，避免生成大字符串。
- 每条记录和整次写盘分别使用自动释放池。当前日志占满预算时跳过历史文件读取。有空间时按 ID 排除已更新的历史记录，继续写入旧日志。仍使用原有 JSON 数组和原子写入方式。
- 抓包开关、内存条数及正文保留规则不变。磁盘上限为 0 时仍不限制文件大小。大正文在内存缓存中仍会占用空间。

### 验证结果

- Xcode 26.6，iPhone 17 Pro / iOS 26.5 模拟器，50 项 XCTest 全部通过。新增 4 项覆盖精确字节边界、超限后停止编码、历史合并和批量写盘。
- macOS 独立进程使用相同模型和修复前后的编码函数，交替各运行 5 次。150 条日志每条含 16 KiB 响应体，文件上限 1 MiB。两版均保留最新 47 条，输出均为 1,033,427 字节。用 `/usr/bin/time -l` 统计的进程峰值内存中位数从 36.5 MiB 降至 7.2 MiB。
- macOS 合成数据连续 100 轮原子写入并读回，每条响应体 32 KiB，上限 10 MiB。交替使用 500 条当前日志和 100 条当前日志加 230 条历史日志，每轮均保留最新 239 条，顺序和大小检查通过。
- 以上结果仅覆盖组件测试和合成负载，未在 iPhone 8 上复测宿主 App。

## 高频日志处理与清理（2026-12-15）

- 悬浮球通过通知读取当前条数，初始化时单独查询数量，无需为计数复制所有模型。详情页只跟随当前日志 ID 更新。内存列表超限时原地移除尾部记录。
- 列表统计和快捷分类复用同一次汇总，接口分组与存储统计也复用汇总逻辑。搜索先匹配地址、方法和请求头或响应头，命中后跳过正文处理。固定模式只对未显示的日志计算待刷新数量。
- 默认业务解析器优先使用解密结果，解密结果为空时直接解析原始数据，避免为二进制内容生成十六进制文本。实际展示二进制内容时使用字节查表。JSON 详情展示和复制复用同一份格式化文本。
- 每次首次变更后安排一次 0.8 秒延迟写盘，期间的更新合并处理。持续有流量时会周期性写盘，写入次数可能高于原先等流量停止后才写盘的方式。清除所有日志时，在同一队列的独占操作中取消待写任务并移除历史文件。仅清除内存时保留已有历史文件。
- 原有抓包开关、正文大小限制、条数配置和磁盘文件格式保持不变。

### 验证结果

- 在优化前用 4 项测试复现持续流量下推迟写盘、清空后旧日志重新出现、搜索命中后仍处理正文、统计重复解析。优化后全部通过。含两条响应的样例中，默认列表汇总触发业务解析的次数从 8 次降至 2 次，接口分组从 4 次降至 2 次。
- 新增另外 2 项测试覆盖悬浮球初始计数、封顶、删除、清空，以及二进制和 JSON 详情展示。Xcode 26.6，iPhone 16e / iOS 26.3 模拟器，完整 XCTest 56 项通过。
- macOS 独立进程使用相同配置，分别对优化前后的模型执行一次默认业务解析。输入为 256 KiB 的 0xFF 字节，交替运行各 5 次，`/usr/bin/time -l` 记录的进程峰值内存中位数从 8.16 MiB 降至 1.75 MiB。该实验只衡量合成响应的解析过程，未覆盖宿主 App 真机运行。

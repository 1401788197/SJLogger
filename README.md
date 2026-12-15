# SJLogger

[![Version](https://img.shields.io/github/v/tag/1401788197/SJLogger?sort=semver)](https://github.com/1401788197/SJLogger/tags)
[![License](https://img.shields.io/cocoapods/l/SJLogger.svg?style=flat)](https://cocoapods.org/pods/SJLogger)
[![Platform](https://img.shields.io/cocoapods/p/SJLogger.svg?style=flat)](https://cocoapods.org/pods/SJLogger)
[![Swift](https://img.shields.io/badge/Swift-5.0-orange.svg?style=flat)](https://swift.org)

SJLogger 是一个 iOS App 内网络日志调试工具，用于在 Debug/测试包里直接查看 HTTP/HTTPS 请求、WebSocket 消息、请求体、响应体、Header、耗时、状态码、失败原因、慢请求和流量统计。

它适合日常开发、测试联调、QA 验证、线上问题复现包排查等场景。很多时候不需要再额外挂 Charles、Proxyman，也不用在 Xcode 控制台里翻一堆日志，点开 App 内悬浮球就能直接看请求详情。

## 解决什么问题

- 在 App 内直接查看接口请求和响应。
- 快速定位接口失败、慢请求、状态码异常、响应体异常。
- 查看第三方 SDK 或业务代码发出的网络请求。
- 按接口路径聚合，找出调用频繁、失败率高、耗时高的接口。
- 搜索 URL、方法、Header、请求体、响应体内容。
- 导出日志、cURL、HAR，方便发给后端或测试同学。
- App 重启后仍可查看持久化日志。
- 请求体/响应体加密时，可配置 AES 或自定义解密器展示明文。
- 支持 WebSocket 连接、断开、收发消息、错误事件记录。

## 功能特性

- 自动捕获 HTTP/HTTPS 请求。
- 悬浮球入口，显示当前日志数量，点击打开日志页。
- 长按悬浮球清空当前内存日志，不会清除磁盘持久化日志。
- 自定义顶部导航栏，不受宿主 App 全局 `UINavigationBar` 样式影响。
- 请求列表和接口分组两种视图。
- 顶部统计：总数、成功率、平均耗时、总流量。
- 快捷筛选：全部、失败、慢请求；类型与状态码在高级筛选中选择。
- 高级筛选：类型、方法、状态码段、慢请求、仅失败。
- 动态/固定刷新模式，查看历史日志时新请求不会打断当前列表。
- 详情页展示请求头、请求体、响应头、响应体、错误、耗时等信息。
- JSON 高亮展示，适配深色/浅色模式。
- 支持复制、分享、cURL 导出、HAR 导出、多选导出。
- 支持日志持久化到磁盘，并按最大存储空间自动裁剪旧日志。
- 设置页集中管理采集、悬浮窗、刷新模式、慢请求阈值、持久化、清理等配置。
- Core 默认零第三方依赖。
- 可选 `SJLogger/Starscream` 子库，用于 Starscream WebSocket 自动记录。

## 截图

<p align="center">
  <img src="IMG_1494.PNG" width="30%" />
  <img src="IMG_1495.PNG" width="30%" />
  <img src="IMG_1496.PNG" width="30%" />
</p>

## 环境要求

- iOS 15.0+
- Swift 5.0+
- Xcode 13.0+

## 安装

CocoaPods Trunk 已转为只读，公共索引中的 SJLogger 版本停留在 0.6.1。安装 0.6.2 时请在 Podfile 中指定 Git 仓库与标签。已有项目请替换原有的 SJLogger 依赖声明，确保所有子库使用相同的来源和标签，然后运行 `pod install`。

### 默认安装

推荐只在 Debug 配置中集成：

```ruby
pod 'SJLogger', :git => 'https://github.com/1401788197/SJLogger.git', :tag => '0.6.2', :configurations => ['Debug']
```

如果你希望所有配置都安装：

```ruby
pod 'SJLogger', :git => 'https://github.com/1401788197/SJLogger.git', :tag => '0.6.2'
```

`pod 'SJLogger'` 默认只会安装 `SJLogger/Core`，不会引入 Starscream。

### Starscream 支持

如果项目里使用 Starscream，并希望自动记录 WebSocket 连接、断开、接收消息、错误等事件：

```ruby
pod 'SJLogger/Starscream', :git => 'https://github.com/1401788197/SJLogger.git', :tag => '0.6.2', :configurations => ['Debug']
```

这个子库会额外引入：

```ruby
pod 'Starscream', '~> 4.0'
```

## 快速开始

在设置完根控制器之后启动 SJLogger：

```swift
#if DEBUG
import SJLogger
#endif

func scene(_ scene: UIScene,
           willConnectTo session: UISceneSession,
           options connectionOptions: UIScene.ConnectionOptions) {
    guard let windowScene = scene as? UIWindowScene else { return }

    window = UIWindow(windowScene: windowScene)
    window?.rootViewController = UINavigationController(rootViewController: ViewController())
    window?.makeKeyAndVisible()

    #if DEBUG
    SJLogger.shared.start()
    #endif
}
```

如果你的 App 后续重新设置了 `window.rootViewController`，比如登录后切换 TabBar、退出登录回到登录页，建议重新调用一次：

```swift
#if DEBUG
SJLogger.shared.start()
#endif
```

`start()` 可以多次调用，内部会处理重复启动，并刷新悬浮窗状态。

## 常用配置

```swift
#if DEBUG
SJLogger.shared.start { config in
    // 是否启用日志采集
    config.isEnabled = true

    // 是否显示悬浮球
    config.showFloatingWindow = true

    // 是否记录请求体/响应体
    config.logRequestBody = true
    config.logResponseBody = true
    config.maxResponseBodySize = 1024 * 1024

    // WebSocket 日志
    config.enableWebSocketLog = true

    // 是否打印到控制台
    config.printToConsole = false

    // 持久化到磁盘，默认开启
    config.persistLogs = true
    config.maxPersistedLogFileSize = 10 * 1024 * 1024

    // 默认监控所有 URL。只有需要白名单时才添加 monitoredURL。
    // config.addMonitoredURL(pattern: "api.example.com")

    // 忽略静态资源或无意义请求
    config.addIgnoredURL(pattern: ".*\\.png$")
    config.addIgnoredURL(pattern: ".*\\.jpg$")
    config.addIgnoredURL(pattern: ".*\\.gif$")
}
#endif
```

## 手动打开界面

```swift
#if DEBUG
// 自动查找当前顶层控制器
SJLogger.shared.showLogList()

// 从指定控制器弹出
SJLogger.shared.showLogList(from: viewController)

// 打开设置页
SJLogger.shared.showSettings(from: viewController)
#endif
```

## 日志导出

```swift
SJLogger.shared.exportLogs { text in
    print(text)
}
```

界面里也可以直接导出：

- 列表页「更多 → 导出当前结果」：将当前筛选结果作为 `.txt` 文件分享。
- 进入选择模式后点击导出：只将选中的日志写入 `.txt` 文件。
- 单条左滑分享、详情页分享：发送 `.txt` 文件附件；复制日志和复制 cURL 仍复制文本。
- 详情页「导出 HAR 文件」：发送 `.har` 文件，可导入支持 HAR 的调试工具。
- 设置页支持查看磁盘持久化日志，并导出为 `.txt` 文件附件。

文件通过系统分享面板交给微信、邮件、「存储到文件」等接收应用，具体目标以设备已安装并支持该文件类型的应用为准。每次导出使用独立文件名；附件放在临时目录，分享完成或取消时保留供接收扩展读取，下次导出回收超过 7 天的旧附件。文件生成失败会显示错误提示。程序化 `exportLogs` 等原有文本 API 保持不变，新增 `SJLogExporter.exportFile(for:format:)` 返回文件 URL。

## 持久化日志

SJLogger 区分两类日志：

- 当前日志：App 本次运行期间采集到的日志，打开日志页默认展示它。
- 持久化日志：写入磁盘的日志，需要在设置页里主动查看或导出。

持久化默认开启。磁盘日志不按条数限制，而是按最大文件空间限制；超过限制时会优先丢弃旧日志。

```swift
SJLogger.shared.start { config in
    config.persistLogs = true
    config.maxPersistedLogFileSize = 20 * 1024 * 1024
}
```

长按悬浮球只会清空当前内存日志，不会清除持久化日志。持久化日志需要到设置页中主动清除。

## 请求体/响应体解密

如果请求体或响应体是加密数据，可以配置展示用的解密器。SJLogger 会把原始 `Data` 传给解密器，解密器返回的字符串会用于 UI 展示和导出。

### AES-CBC-PKCS7

```swift
SJLogger.shared.start { config in
    config.setAESBodyDecryptor(
        key: "1234567890123456",
        iv: "1234567890123456"
    )
}
```

说明：

- key 支持 16、24、32 字节。
- iv 默认可不传，不传时内部会使用 key。
- 会优先把 body 当作 Base64 字符串解密，失败后再按原始 bytes 解密。

### 自定义解密

```swift
SJLogger.shared.start { config in
    config.setBodyDecryptor { data in
        // 返回 nil 时会回退到 UTF-8/Hex 展示
        return String(data: data, encoding: .utf8)
    }
}
```

## App 业务结果与错误

默认识别 HTTP/HTTPS 响应的顶层 `code` 和 `message`（兼容 `msg`）：`code == 0` 为业务成功，非 0 为业务失败。支持整数和整数字符串，兼容现有 `bodyDecryptor` 解密后的 JSON。例如 HTTP 200 返回：

```json
{"code": 4, "message": "库存不足", "data": null}
```

列表显示「业务失败 · 4 · 库存不足」，保留 HTTP 200；详情页优先展示业务码与说明。业务失败计入失败快捷筛选、接口聚合及统计，不再计入成功率。高级筛选可单独选择「业务失败」；HTTP 2xx 筛选仍表示原始 HTTP 状态，可与「仅失败」组合查找 HTTP 成功但业务失败的请求。文本与 HAR 导出保留业务结果，HAR 的 HTTP status 不变，额外信息位于 `_businessResult`。

没有完整业务字段、无效 JSON、未记录/超过大小限制的响应体不会被猜测为业务失败；WebSocket 消息不使用此判断。旧持久化日志也按当前规则解析，若响应加密，查看前仍需设置对应解密器。

其他 App 或第三方接口可定制规则、限定域名，或设为 `nil` 关闭：

```swift
SJLogger.shared.start { config in
    config.businessResultParser = { log in
        guard log.host == "api.example.com" else { return nil }
        return SJBusinessResult.parseJSONEnvelope(log)
        // 自定义协议可返回 SJBusinessResult(code: "E_STOCK", message: "库存不足", isSuccess: false)
    }
    // config.businessResultParser = nil
}
```

解析闭包仅运行时有效，可能在主线程或存储队列调用，应保持线程安全、无副作用；不要在内部读取 `businessResult`、`businessError`、`isSuccess`、`isFailure`，以免递归。


### 请求取消

`NSURLErrorDomain / -999` 单独显示为「已取消」，不计入成功或失败。列表和高级筛选支持单独查看取消请求，顶部统计、接口聚合及 `getStatistics()`（新增 `cancelled` 字段）分别统计取消数量。成功率统一按 `成功 /（成功 + 失败）` 计算，取消、进行中、重定向和未归类事件不进入分母；无成功或失败样本时显示 0%。HTTP 状态码筛选仍按原始状态码匹配。

详情及文本/HAR 导出保留原始错误说明、错误域、错误码和可观察到的取消来源（`URLProtocol.stopLoading` 或 `URLSession.didCompleteWithError`）。HAR 新增 `_cancelled`、`_error`、`_errorDomain`、`_errorCode`、`_cancellationSource` 扩展字段。拦截器无法判断业务层是页面退出、刷新还是其他原因，因此不会自动推断具体取消原因。

旧持久化日志可以继续读取；由于旧格式只有本地化错误文本，缺少错误域/码，历史取消记录不会被猜测性地重新分类。新采集日志使用结构化字段判定。

## WebSocket 日志

### 手动记录

Core 模块不依赖任何 WebSocket 库，也可以手动记录事件：

```swift
import SJLogger

SJLogger.logWebSocket(url: "wss://example.com/socket", event: .connected([:]))
SJLogger.logWebSocket(url: "wss://example.com/socket", event: .text("hello"))
SJLogger.logWebSocket(url: "wss://example.com/socket", event: .disconnected("normal", 1000))
SJLogger.logWebSocket(url: "wss://example.com/socket", event: .error(error))

// 发送方向需要在 write 的地方补充记录
SJLogger.logWebSocketSent(url: "wss://example.com/socket", text: "client message")
```

### Starscream 自动记录

安装：

```ruby
pod 'SJLogger/Starscream', :git => 'https://github.com/1401788197/SJLogger.git', :tag => '0.6.2'
```

接入方式是用 `SJStarscreamProxy` 包一层你原来的 `WebSocketDelegate`。原来的代理不会失效，因为 proxy 记录日志后会继续转发事件。

```swift
import SJLogger
import Starscream

final class ChatSocketManager: NSObject, WebSocketDelegate {
    private var socket: WebSocket?
    private var loggerProxy: SJStarscreamProxy?
    private let urlString = "wss://example.com/socket"

    func connect() {
        let request = URLRequest(url: URL(string: urlString)!)
        let socket = WebSocket(request: request)

        // 关键：proxy 要强持有，否则会释放
        let proxy = SJLogger.starscreamProxy(url: urlString, forwarding: self)
        loggerProxy = proxy

        socket.delegate = proxy
        socket.connect()

        self.socket = socket
    }

    func didReceive(event: WebSocketEvent, client: WebSocketClient) {
        // 这里仍然是你原本的业务代理逻辑
    }

    func send(_ text: String) {
        socket?.write(string: text)

        // Starscream delegate 监听不到发送方向，需要在发送处补一条
        SJLogger.logWebSocketSent(url: urlString, text: text)
    }
}
```

注意：

- 必须强持有 `loggerProxy`。
- 设置 proxy 后不要再执行 `socket.delegate = 其他对象`，否则会覆盖日志代理。
- Starscream 自动记录连接、断开、接收、错误、ping/pong 等事件。
- 发送消息需要在调用 `write` 的地方手动补充。

## 界面说明

- 悬浮球：点击打开日志页，长按清空当前日志。
- 顶部统计：总数、成功率、平均耗时、总流量。
- 请求页：按请求/事件逐条展示。
- 接口页：按 path 聚合接口，展示调用次数、成功率、平均耗时。
- 搜索：支持 URL、方法、Header、请求体、响应体。
- 快捷筛选：全部、失败、慢请求；类型与状态码在高级筛选中选择。
- 高级筛选：类型、方法、状态码段、慢请求、仅失败。
- 详情页：查看 Header、Body、错误、耗时，支持复制/分享/导出。
- 设置页：管理采集开关、悬浮球、刷新模式、慢请求阈值、持久化、清理。

## API 总览

```swift
SJLogger.shared.start()
SJLogger.shared.stop()

SJLogger.shared.showFloatingWindow()
SJLogger.shared.hideFloatingWindow()

SJLogger.shared.showLogList()
SJLogger.shared.showSettings()

SJLogger.shared.clearLogs()
SJLogger.shared.exportLogs { text in }
SJLogger.shared.getStatistics { stats in }

SJLogger.logWebSocket(url: "wss://...", event: .text("..."))
SJLogger.logWebSocketSent(url: "wss://...", text: "...")
```

## 注意事项

- 建议只在 Debug 或内部测试包中使用。
- 日志可能包含 token、cookie、用户隐私数据、业务敏感数据，导出和分享前请确认安全。
- 如果业务请求体/响应体很大，建议合理设置 body 大小和持久化空间限制。
- 某些自定义 `URLSessionConfiguration` 或特殊三方网络库，需要在项目中实际验证捕获效果。
- 如果使用 `SJLogger/Starscream`，请确认没有其他代码后续覆盖 `socket.delegate`。

## 示例项目

```bash
cd Example
pod install
open SJLogger.xcworkspace
```

## 项目结构

```text
SJLogger
├── Core
│   ├── SJURLProtocol.swift
│   ├── SJURLSessionSwizzler.swift
│   ├── SJLoggerStorage.swift
│   └── SJLogExporter.swift
├── Extensions
│   ├── SJLogger+WebSocket.swift
│   └── SJStarscreamAdapter.swift
├── Models
│   ├── SJLoggerModel.swift
│   ├── SJLoggerConfig.swift
│   ├── SJLogQuery.swift
│   └── SJEndpointGroup.swift
├── UI
│   ├── SJLogListViewController.swift
│   ├── SJLogDetailViewController.swift
│   ├── SJLogFilterViewController.swift
│   ├── SJLoggerSettingsViewController.swift
│   ├── SJEndpointListViewController.swift
│   ├── SJFloatingWindow.swift
│   └── SJUIComponents.swift
└── SJLogger.swift
```

## 列表显示与刷新

- 请求页和接口页共用同一份筛选结果，搜索 URL、方法、Header、请求体和响应体；取消搜索会同时恢复两页。
- 状态栏显示「实时 / 已暂停 / 历史快照」及「显示条数 / 当前总条数」。没有匹配结果时会解释原因，并提供「重置筛选」。重新打开日志页不会继承上次搜索。
- 两页都可下拉刷新，也可点击状态栏「刷新」。暂停模式保持当前顺序，已有请求的响应仍会更新；新请求按 ID 识别，即使已达到容量上限也会提示。空列表收到首条匹配请求时自动展示。
- 「更多 → 选择日志」支持逐条选择、取消、全选和导出，状态栏显示已选数量。选择期间暂停数据变动，退出后恢复。
- 详情页会跟随正在进行的请求更新，Body 支持文本选择和独立复制。持久化日志保持快照展示，不能通过左滑误删当前日志。
- 高级筛选的「重置」只重置面板条件，点击「应用」后生效；「取消」放弃本次修改。

## 更新日志

### 0.6.2（2026-12-15）

- 持久化时按新到旧逐条编码，达到文件上限即停止，降低大批量日志写盘的内存峰值。
- 修复持续有请求时迟迟无法写盘、清除全部日志后旧记录可能重新出现的问题。
- 减少悬浮球计数、列表统计、搜索和详情展示时的重复复制与解析，优化二进制响应处理。
- 保留既有抓包开关、缓存条数与持久化文件格式。

### 0.6.1（2026-11-24）

- 请求取消单独分类、显示和筛选，不再计入失败；成功率按成功与失败样本计算。
- 详情及文本/HAR 导出保留错误域、错误码和可观察到的取消来源，兼容旧日志读取。
- 修复完成回调重入 `stopLoading()` 时，成功请求可能被覆盖为取消的问题。
- 完整模拟器 XCTest 46 项通过，包含取消分类、持久化兼容、界面与回调时序回归。

### 0.6.0（2026-11-12）

- 列表、单条详情和持久化日志统一分享 TXT 文件附件，HAR 导出改为 HAR 文件；复制功能仍使用文本。
- 新增 App 业务结果识别，HTTP 200 的业务错误在列表、详情、失败筛选、统计和导出中一致呈现。
- 修复接口页搜索取消后仍显示空结果、暂停模式容量满后漏报新日志、空列表首条数据不展示的问题。
- 统一请求/接口数据源、失败判定和筛选计数，增加请求完成后的详情更新。
- 增加状态栏、筛选重置、两页下拉刷新、选择计数及全选；优化键盘避让、空状态和顶部按钮布局。
- 更新示例工程至 Swift 5，补充界面与数据回归测试。


### 0.5.0

- 重构日志列表顶部布局，减少常驻区域占用并支持滚动收起。
- 新增当前域名展示、域名切换和日志数量统计。
- 新增失败、慢请求快捷筛选，并统一请求与接口视图的筛选状态。
- 优化接口聚合规则，按域名与路径分组并在下钻时保留域名。
- 优化日志行、搜索、统计和更多操作的交互与视觉层级。
- 提高抓包、持久化、导出和界面打开流程的稳定性，并补充回归测试。

### 0.4.0

- 新增自定义导航栏，避免宿主项目全局导航栏样式影响 SJLogger 界面。
- 新增接口分组、顶部统计、高级筛选、动态/固定刷新模式。
- 新增 JSON 高亮、cURL/HAR 导出、多选导出。
- 新增磁盘持久化，并支持按最大存储空间限制。
- 新增设置页，可查看/导出/清理持久化日志。
- 新增 AES 和自定义请求体/响应体解密器。
- 新增 `SJLogger/Starscream` 可选子库。
- 优化悬浮球尺寸和长按清空当前日志行为。

### 0.3.0

- 支持 HTTP/HTTPS 请求捕获。
- 支持日志列表、详情、搜索、复制、分享、悬浮球入口。

## 作者

Shengjie

## License

SJLogger is available under the MIT license. See the LICENSE file for details.

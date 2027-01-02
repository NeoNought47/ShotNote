# CLAUDE.md

给在这个仓库里工作的 Claude Code 看的说明。Leon 和 Chloe 两个人的 Claude 都按这份约定来。

## 项目是什么

ShotNote：一款仅 iOS 的 vlog 拍摄规划 App。
出门前先列好拍摄清单，到每个地点按清单拍 10 秒以内的短片段，回家后一键按顺序拼成 vlog，再导出到相册。

- MVP 没有后端，数据全部存在手机本地。多人共同编辑清单留到 v2
- 需求见 `docs/requirements.md`，数据模型见 `docs/data-model.md`，进度见 `docs/roadmap.md`

## 两位开发者都在边做边学

Leon 熟悉 Java，Chloe 学过前端课，两人都是第一次写 Swift 和 iOS。所以：

- 代码可以由 Claude 写，但要讲清楚每一块在做什么，让他们能看懂、能自己改
- 需求、数据模型、架构、接口这类**设计决定由他们做**：先讲概念，给 2～3 个方案和取舍，等他们选
- 新概念尽量用 Java 做类比解释
- 回答用中文

## 技术栈和架构

- SwiftUI + SwiftData + AVFoundation（相机、拼接导出）
- 分层：页面（Views）→ ViewModel → Repository → 数据模型（Models）
- **读和写都走 Repository**，页面不直接用 `@Query`，也不直接碰 `ModelContext`
- Repository 通过构造函数接收 `ModelContext` 和 `VideoStorage`（App 里传真实数据库和 Application Support/Videos，测试里传内存数据库和临时文件夹）
- 最低 iOS 26.0；测试和运行用 **iPhone 17 模拟器**，不要用 My Mac；相机等模拟器做不了的功能用自己的 iPhone 真机测（免费 Apple ID 签名，7 天后要重新运行一次）

## 目录

```
ShotNote/                    Xcode 项目
  ShotNote/Models/           Plan、Shot、Clip（SwiftData @Model）
  ShotNote/Repositories/     增删改查和业务规则
  ShotNote/Storage/          VideoStorage：视频文件的命名、路径、删除
  ShotNote/Camera/           相机：权限、CameraService（session、录制、10 秒上限）、画面预览
  ShotNoteTests/             单元测试（XCTest）
docs/                        需求、数据模型、协作约定、进度
```

项目用文件夹引用，在这些文件夹里新建的 .swift 文件会自动加入项目。

## 数据模型要点

- **Plan**（计划）1:N **Shot**（段落，清单里要拍的一项）1:N **Clip**（片段，实际拍下的一条视频）
- Shot 和 Clip 是两个不同的东西，代码里不能合并。界面上的叫法可以另外商量
- 关系用对象引用（`plan.shots`、`shot.plan`），删除用 `deleteRule: .cascade`
- `Shot.selectedClipId` 存 UUID，不用对象引用（避免和 `clips` 关系混淆）
- `sortIndex` 从 1 开始连续：新增排最后，删除后后面的减 1，拖动后重新编号
- 视频文件存在沙盒的 Application Support/Videos，数据库只存文件名。裁剪不改原视频，只记 `trimStart` / `trimEnd`
- 级联删除只删数据库记录，**视频文件要先手动删**（用 VideoStorage），再删记录
- 导出规则见 `Shot.clipForExport()`：选中的那条 → 否则最新拍的 → 都没有就跳过

## 代码风格

在不影响性能和语法正确的前提下，**可读性优先，尽量像 Java**：

- 变量写明类型：`let plans: [Plan] = try repository.fetchAllPlans()`
- 访问自己的字段写 `self.`
- 闭包写完整参数和类型：`{ (a: Shot, b: Shot) -> Bool in return a.sortIndex < b.sortIndex }`，少用 `$0` 和省略写法
- 能用普通 for 循环和 if 讲清楚的，不用 `map` / `filter` / `reduce` 链式写法
- 用 `class` + `init`，方法用 `func xxx() -> 类型` 的形式
- 判空**不用 `if let`**，写成像 Java 的样子：`if clip.shot != nil { let shot: Shot = clip.shot! ... }`。`!` 只在刚判断过 `!= nil` 的地方用
- 注释用中文，Swift 特有写法（optional、`!`、`@Model`、`throws/try`）第一次出现时加一句解释

## 测试

- 每个 Repository 和模型方法都要有单元测试，放在 `ShotNoteTests/`，一个类对应一个测试文件
- 结构：准备 → 操作 → 检查
- 涉及数据库的测试用内存数据库（`ModelConfiguration(isStoredInMemoryOnly: true)`），每个测试新建一个
- Xcode 里 ⌘U 跑全部测试。命令行：

```bash
cd ShotNote && xcodebuild test -project ShotNote.xcodeproj -scheme ShotNote -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:ShotNoteTests
```

## Git 流程

- GitHub Flow：从 `main` 开分支 → 提交 → 推送 → 开 PR → 合并 → 删分支
- **不要直接推 main**，也不要 force push
- 分支名：`feat/xxx`、`fix/xxx`、`docs/xxx`
- Commit 信息：`英文说明 | 中文说明`，例如 `Add PlanRepository and tests | 写完PlanRepository和测试`
- PR 标题和描述简短，不加 "Generated with Claude Code" 之类的标签
- 提交前确认测试全部通过；不要提交 `xcuserdata/`、`DerivedData/`
- **Bundle ID 保持 `com.neonought.Shotnote`（小写 n），不要改成 ShotNote**：苹果的 bundle ID 不区分大小写，旧 ID 已经注册过，改了大小写真机签名会报 "Failed Registering Bundle Identifier"。桌面上显示的名字来自 target 名，已经是 ShotNote
- **不要提交 `project.xcproj` 里的 `DEVELOPMENT_TEAM`**：每人用自己的免费 Apple ID 签名真机，Team 不同，提交会覆盖对方的设置。模拟器不需要 Team

## 已知 TODO

- 暂无

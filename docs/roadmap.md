# 整体进度

| 阶段 | 谁来做 | 产出 | 状态 |
|---|---|---|---|
| 0. 需求对齐 | 两人一起 | [需求文档](requirements.md)、[协作约定](collaboration.md) | ◐ 进行中 |
| 1. 技术方案 | 各写各的，一起评审 | 技术方案 + [数据模型](data-model.md) | ◐ 数据模型已完成，技术方案待写 |
| 2. 接口契约 | 后端起草，前端评审 | API 文档 | ☐ |
| 3. 并行开发 | 各自 | 代码 + Mock | ◐ Leon 的数据层进行中 |
| 4. 联调 | 两人一起 | 联调清单 | ☐ |
| 5. 测试上线 | 两人一起 | 上线清单 | ☐ |
| 6. 复盘 | 两人一起 | 复盘记录 | ☐ |

## 阶段 0 待办

- [x] 需求文档初稿（v0.1）
- [x] 建 GitHub 仓库，Chloe 已加入
- [x] 两人都跑通一遍 PR 流程（开分支 → 提交 → 推送 → 开 PR）
- [x] Chloe 审阅需求文档，补充页面和交互细节
- [ ] 确认需求文档第 12 节「待确认问题」（先定第 1 条：MVP 要不要后端；第 9 条：相机和导出模块谁做）
- [x] 填完协作约定里的空（沟通方式和同步频率）
- [x] Chloe：竞品分析（Setlog）
- [x] Chloe：Figma wireframe 和 low-fi prototype 
- [ ] 双方确认后，需求文档升级为 v1.0

## Leon 接下来（按顺序）

**已完成**
- [x] 起草数据模型（计划、段落、片段的字段和关系），见 [data-model.md](data-model.md)（12-16）
- [x] Xcode 项目建好（后来改名为 ShotNote），iPhone 17 模拟器跑通（PR #8，12-20）
- [x] 数据模型写成代码：Plan / Shot / Clip + 9 个单元测试（PR #9，12-20）
- [x] PlanRepository（增删改查）+ 4 个单元测试（PR #10，12-21）

**进行中**
- [ ] 学 Swift 基础：看 freeCodeCamp 视频，边看边做项目里的练习
- [ ] 练习：`Plan.exportableShotCount()` 和它的测试（Plan.swift、ModelTests.swift 里的 TODO）
- [ ] ShotRepository：新增排最后、删除后序号重排、拖动排序、改标题和备注 ← **下一步**
- [ ] ClipRepository：新增片段、删除片段（删的是选中的那条时清空 selectedClipId）、设为选中、裁剪

**之后**
- [ ] VideoStorage：视频文件的保存、查找、删除；回去补 `deletePlan` 里删视频文件的 TODO
- [ ] 写接口说明给 Chloe：Repository 每个方法的名字、参数、作用（阶段 2 接口契约）
- [ ] 相机小实验：App 内拍摄 + 10 秒自动停止（需要真机，模拟器没有摄像头）
- [ ] 视频小实验：多段视频按顺序拼接并导出到相册
- [ ] Chloe 确认需求后，写阶段 1 技术方案
- [ ] 建 GitHub Projects 看板（随时穿插）
- [ ] 仓库 Settings 里开 "Automatically delete head branches"（合并 PR 后自动删远程分支）
- [ ] ~~跑通 Spring Boot 骨架~~：Chloe 定了本期 MVP 不需要后端，挪到 v2（多人共同编辑拍摄清单）

## Chloe 接下来

- [ ] Review PR #7（数据模型），回答 data-model.md 第 6 节两个待确认问题
- [ ] 设计稿补上删除计划的确认弹窗
- [ ] 高保真设计
- [ ] 学 SwiftUI 基础
- [x] App 名字定为 ShotNote（2027-01-01，之前 codename 是 Shotnote）
- [ ] 界面上 Shot / Clip 的叫法（Q13）：界面可以统一叫法，但代码里 Shot（计划要拍的段落）和 Clip（实际拍下的片段）要分开

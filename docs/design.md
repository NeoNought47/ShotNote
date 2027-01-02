# 设计进度
 
## Figma 入口 Dec 26 2026
- 设计稿（最新）：[lofi#2 · mid-fi 黑白版](https://www.figma.com/design/jJen5I0l5v15mL4fXYIFf8/-1?node-id=65-544)
- 状态：初稿，待评审；未经用户验证，还没有连 prototype 跳转
 
### 屏幕（共 16 屏，以书展场景为例）参照[FigJam](https://www.figma.com/board/tjjV0W91FryYiHevT027F0/brainstorming?node-id=27-130&t=f92lbL6zXmatiXr6-4)
| 部分 | 屏幕 | 内容 |
|---|---|---|
| A. 计划 | 01–06 | 首页、新建、写 shot（一行一个）、shot 详情 |
| B. 拍摄 | 07–11 | Shot list、相机、录制中、保存 / 重拍、回到列表 |
| C. 计划有变 | 12–13 | 把临时拍摄放进列表、删除 shot |
| D. 完成 | 14–16 | 全部拍完、预览、导出 |
 
### 相比 lofi#1 的主要改动
- 新增录制中、保存 / 重拍、全部拍完
- 保存后回到 shot list，继续拍下一个
- 进度格数和 shot 数一致
- 去掉 Profile 和新建时的封面上传
- 颜色、文字样式、按钮和 shot 列表做成变量或组件
 
### 待确认
- [x] App 名定为 ShotNote
- [ ] 每拍一条都要确认“保存 / 重拍”，会不会打断拍摄
- [ ] 临时拍摄是否默认插在上一个已拍 shot 之后
- [ ] v1 是否包含：共同编辑、登录、时间 / 地点提醒、Archive 页

### 拍摄页已确定（2027-01-02，Chloe）
- 重拍（Retake）：旧的那条直接删掉，换成新的
- 点 Keep shot 以后：回到清单页面
- 前置摄像头：存下来的视频左右翻转，和预览一样
- 录像中不能切换前后摄像头，切换按钮隐藏

## Figma 入口 Dec 15 2026
- 设计稿：[lofi#1](https://www.figma.com/design/jJen5I0l5v15mL4fXYIFf8/-1?node-id=9-3552&t=a744akwrggNe5lL2-4)
- User journey / User flow：[FigJam](https://www.figma.com/board/tjjV0W91FryYiHevT027F0/brainstorming?node-id=27-130&t=f92lbL6zXmatiXr6-4)


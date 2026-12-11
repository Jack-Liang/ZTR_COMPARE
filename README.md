# ZTR_COMPARE

基于 abapGit 的跨系统传输请求（Transport Request）代码对比工具：给定一个 TR 号和一个 RFC 目标，把同一批对象在**本地系统**与**远端系统**分别序列化，再用 abapGit 的 HTML diff 页面并排展示差异。

## 功能

- 输入传输请求号 + 类型 3 的 RFC 目标，一键比对两系统代码
- 复用 abapGit 的序列化引擎与 diff 视图（按行差异、忽略缩进/注释/大小写等视图选项）
- 序列化路径固定为 `/src/{对象类型}/{对象名}/`，不依赖包结构，两端路径天然对齐
- 输出统计：对象数、本地/远端文件数、差异文件数
- 可勾选「仅主语言」（默认开启），过滤翻译文件

## 依赖

- 本地与远端系统均安装 **abapGit 开发者版**（全局类，非单程序版），702 SP8+
- 远端系统需额外安装本仓库中的函数组 `ZABAPGIT_RFC_SER`（含 FM `Z_ABAPGIT_SERIALIZE_RFC`）及 `ZCL_ABAPGIT_TR_SERIALIZER`
- 一个指向远端系统的 **类型 3（ABAP）RFC 目标**

## 安装

1. 用 abapGit 在两端系统分别导入本仓库（`.abapgit.xml` 中 STARTING_FOLDER 为 `/src/`，FOLDER_LOGIC 为 PREFIX）。
2. 激活全部对象。
3. 若系统里**已存在** `ZCL_ABAPGIT_USER_EXIT` 用户出口类，不要重复创建：把本仓库该类里 `zif_abapgit_exit~on_event` 的实现手工合并进现有出口类即可（其余方法保持空实现）。

## 使用

运行报告 `ZABAPGIT_TR_COMPARE`：

- **传输请求**：待对比的 TR 号（F4 可弹出选择）
- **RFC 目标**：远端系统（F4 仅列出类型 3 连接）
- **仅主语言**：默认勾选

执行后打开 abapGit HTML diff 页面；关闭页面回到列表后，底部输出消息摘要（错误、版本告警、差异统计）。

## 主要对象

| 对象 | 类型 | 作用 |
| --- | --- | --- |
| `ZABAPGIT_TR_COMPARE` | 报告 | 选择屏幕与入口，承载 GUI 哑屏幕 1001 |
| `ZCL_ABAPGIT_TR_COMPARE` | 类 | 主编排：取 TR 对象、双端序列化、状态计算、打开页面 |
| `ZCL_ABAPGIT_TR_SERIALIZER` | 类 | 共享序列化器，本地与远端 RFC 共用 |
| `ZCL_ABAPGIT_TR_DIFF_PAGE` | 类 | 继承 abapGit diff 基类，用内存中的双端文件构建 diff 页面 |
| `ZCL_ABAPGIT_USER_EXIT` | 类 | abapGit 用户出口，拦截自定义动作 `ztrdiff_show` 打开页面 |
| `ZABAPGIT_RFC_SER` | 函数组 | 远端 RFC 序列化（`Z_ABAPGIT_SERIALIZE_RFC`） |

## 注意事项

- **两端 abapGit 版本需一致**。不一致时工具会给出 WARNING，因为序列化格式可能不同，会产生假差异。
- 远端 FM 接口只用标准类型；文件与错误信息经 `EXPORT ... TO DATA BUFFER` 打包成 XSTRING 传输，由本地用相同类型解包，因此两端需装有相同版本的 abapGit 与本仓库。
- RFC 场景无 GUI 进度条，FM 内使用空进度指示器。

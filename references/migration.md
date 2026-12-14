# 迁移指南（换文件夹 / 换电脑）

本助手由两部分组成，迁移时都要带上：

```
<工作区>/.trae/skills/gcam-china-assistant/     ← 助手本体（技能说明 + 知识库 + 脚本）
<工作区>/                                       ← GCAM-China 发行包（模型本体，另行拷贝）
```

## 1. 换文件夹（同一台电脑）

1. 把整个 `.trae\skills\gcam-china-assistant` 文件夹复制到**新工作区根目录**下的 `.trae\skills\` 中，保持层级不变：

```
<新工作区>\.trae\skills\gcam-china-assistant\SKILL.md
```

2. 确认新工作区根目录下有 `exe\`（脚本靠"向上查找含 exe 的目录"来定位工作区，层级对了就不用改脚本）。
3. 运行自检，确认路径全部可解析：

```powershell
powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\validate-config.ps1
```

4. 如 `JAVA_HOME` 变了：改 `exe\run-gcam.bat` 里的 `SET JAVA_HOME=...`；`run-gcam.ps1` 会先检查 `D:\jdk-18.0.1.1`，不存在时会提示并回退到系统 Java。
5. 需要更新的只有"实测类"内容：`references/workspace-map.md`（组件数、输出库名、基线耗时）。跑一次自检 + 一次快速试跑后按实际值改掉即可。

## 2. 换电脑

### 2.1 打包

```powershell
powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\export-skill.ps1
```

会在工作区根目录生成 `gcam-china-assistant.skill`（zip 格式，含 PDF 手册与全部参考文档，约 3 MB）。

### 2.2 在新电脑上安装（二选一）

**方式 A：装到某个 GCAM-China 工作区（推荐）**

1. 先把 GCAM-China 发行包解压到新电脑，例如 `E:\gcam-china`；
2. 把 `gcam-china-assistant.skill` 复制过去，重命名为 `.zip` 后解压；
3. 把解压出的 `gcam-china-assistant` 文件夹放到：

```
E:\gcam-china\.trae\skills\gcam-china-assistant\
```

4. 用新版 Trae 打开 `E:\gcam-china`，技能会自动被识别（技能列表中出现 gcam-china-assistant）。
5. 首次启动按顺序跑三条命令，完成版本对齐与自检：

```powershell
cd E:\gcam-china
powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\detect-version.ps1
powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\refresh-facts.ps1
powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\validate-config.ps1
```

若第一条就报版本差异，先按 `versioning.md` 核对，再执行第二条。

**方式 B：装成全局技能（所有工作区可用）**

一条命令安装（会自动清理机器相关生成物）：

```powershell
powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\install-global.ps1 -Force
```

目标目录：

```
C:\Users\<用户名>\.trae-cn\skills\gcam-china-assistant\
```

全局副本是**快照**：修改工作区内的助手后需重新运行该脚本同步。全局模式下脚本定位工作区会退化为"当前目录向上查找"，因此**运行脚本前先 cd 到工作区根目录**：

```powershell
cd E:\gcam-china
powershell -ExecutionPolicy Bypass -File "C:\Users\<用户名>\.trae-cn\skills\gcam-china-assistant\scripts\validate-config.ps1"
```

## 3. 换电脑后的必查清单

| 检查项 | 原因 | 做法 |
|---|---|---|
| **模型版本是否与知识库一致** | 新电脑上的 GCAM-China 可能是 v6/v7/v9，区域与技术命名会变 | 先跑 `scripts\detect-version.ps1`；不一致再跑 `scripts\refresh-facts.ps1`，并按 `versioning.md` 逐项核对 |
| 64 位 Java 18（或兼容版本） | GCAM 依赖 JVM | 装好后改 `exe\run-gcam.bat` 的 `JAVA_HOME`，或在文档中记录新路径 |
| Microsoft Visual C++ 2015+ 运行库（64 位） | gcam.exe 依赖 | 缺了会在启动阶段崩 |
| 路径中尽量无空格、无中文 | BaseX 数据库与 Java 对路径敏感 | 例如 `E:\gcam-china` |
| `exe\.basex` 里的绝对路径 | 该文件内容包含 `DBPATH/REPOPATH/WEBPATH` 的绝对路径，且与当前包路径一致 | 若迁移后数据库打不开：先备份，再删除 `exe\.basex`，让模型运行时重建 |
| `exe\configuration*.xml` 中的输出库 | 可能指向不存在的目录 | 跑 `validate-config.ps1`，它会检查 `xmldb-location` 父目录 |
| 磁盘空间 | 每个情景输出库 1–3 GB | 预留 ≥20 GB |

## 4. 不需要迁移的东西

- `output\` 下的数据库（体积大，且与本机运行绑定）；
- `exe\logs\`、`exe\restart\`（都是运行产物）；
- `input\gcamdata\xml\`（属于 GCAM 发行包，跟着发行包走，不跟助手走）。

## 5. 一句话总结

助手的文件夹原样搬走即可；**换机器时真正要动的只有四样**：模型版本核对（`detect-version.ps1` + `refresh-facts.ps1`）、`JAVA_HOME`、`xmldb-location` 的父目录、以及 `workspace-map.md` 里的实测值。

# Rime（万象拼音）

本目录是 `~/Library/Rime` 的**版本化补丁层**，不是完整配置副本。

- 上游：`amzxyz/rime-wanxiang` 的 Base 安装包（全拼 + 双拼，带声调词库与 Lua 扩展），版本和 SHA-256 锁在 [`lock.json`](lock.json)。
- 上游安装包体积大（解压约 68 MB，其中 `dicts/jichu.dict.yaml` 单文件 51 MB），不入库；安装与升级时按 `lock.json` 下载并校验。
- 本仓库只保存**易变、属于个人选择的部分**，每次安装/升级后覆盖到 `~/Library/Rime`，因此升级不会冲掉。

## 文件

| 文件 | 作用 |
|---|---|
| `lock.json` | 万象版本、安装包名、SHA-256、字节数，以及语法模型 `models` 列表 |
| `wanxiang.custom.yaml` | 主方案补丁：双拼键位（微软双拼）、26 键、候选数 6、置顶词库指向 |
| `wanxiang_phrase.custom.yaml` | 自定义词库转换方案补丁，与上面成对修改 |
| `wanxiang_phrase_my.dict.yaml` | 本机置顶自定义词（`张万鹏`、`Go`、`Amazon` 等） |
| `default.custom.yaml` | 全局补丁：只挂 `wanxiang` 一个方案，方案选单热键关闭 |
| `squirrel.yaml` | 候选窗外观与 `app_options`（终端与 Neovide 默认中文，输入法切换交给 `im-select`） |

## 安装 / 升级

```bash
make rime          # 全新安装或重装（旧 ~/Library/Rime 整体改名备份）
make rime-update   # 升到最新正式版，保留 *.userdb / sync 等用户数据
make rime-deploy   # 只把补丁推进 ~/Library/Rime 并重新部署（改外观/键位后用它）
make rime-model    # 只补语法模型（约 390 MB），不动词库与用户数据
make rime-check    # 体检：版本、补丁、外观、模型、部署产物、最近报错（只读）
```

也可以直接调用脚本：

```bash
scripts/rime-install.sh
scripts/rime-update.sh v18.2.1   # 指定版本（也能用来回退）
scripts/rime-deploy.sh           # 只部署补丁
scripts/rime-model.sh --check    # 只检查语法模型是否已装
scripts/rime-check.sh            # 全量体检（只读，有问题退出码 1）
```

两个安装脚本都会用鼠鬚管的 `rime_deployer --build` 重新部署并重启 Squirrel。

## 语法模型

- `wanxiang-lts-zh-hans.gram` 是万象的 Grammar 模型（约 390 MB），来自同作者的 `amzxyz/rime-wanxiang-data` 仓库 `LTS` 发布，和词库包**不是同一个 release**，地址和大小写在 `lock.json` 的 `models` 里。
- 它参与整句的组合与排序；缺了它输入照样能用，但长句预测、上下文排序明显变弱，Squirrel 日志会刷 `attempt to open non-existent file '...wanxiang-lts-zh-hans.gram'`。
- 不想占这 390 MB：`RIME_SKIP_MODEL=1 make rime`（或 `make rime-update`）跳过下载，之后随时 `make rime-model` 补上。

## 约束

- **候选数 ≤ 6**：万象的声调方案把 `7 8 9 0` 用作声调键，`page_size` 超过 6 会抢键。
- **双拼键位**改在 `wanxiang.custom.yaml` 的 `wanxiang_algebra:/base/<名称>`，可选名称见上游 `wanxiang_algebra.yaml` 的 `base:` 分组（全拼、微软双拼、小鹤双拼、自然码、搜狗双拼、智能ABC、紫光双拼、国标双拼、拼音加加、乱序17、蓝天双拼、大牛双拼、首道双拼、自然龙、汉心龙、万象双拼）。
- **升级会覆盖** `~/Library/Rime` 下由上游提供的文件；个人改动只写在上面这几份 `.custom.yaml` / `.dict.yaml` 里，才不会被冲掉。
- **外观文件要复制一份到 `build/`**：Squirrel 只读 `~/Library/Rime/build/squirrel.yaml`，`rime_deployer` 不会编译它。少了这份，候选窗会退回内置主题（颜色、字体、边框宽度都会变）。两个脚本都已在部署后自动 `install squirrel.yaml build/squirrel.yaml`。
- `~/Library/Rime` 里不要再 `git init`：Rime 目录只由本仓库管理，历史在本仓库里。
- 回滚：`rime-install.sh` 会把旧目录改名成 `~/Library/Rime.bak-<时间戳>`，反向 `mv` 回去再部署即可。

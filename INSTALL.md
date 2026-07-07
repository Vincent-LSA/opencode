# 安装 opencode

本项目(`Vincent-LSA/opencode`)在 **macOS、Linux、Windows** 上都可以用一行命令安装。

> [!IMPORTANT]
> 一行命令安装的前提是:本仓库的 **GitHub Releases** 里已经发布了对应平台的预编译二进制。
> 如果你的 fork 还没有发布过 Release,请先看下面的 [**从源码构建**](#从源码构建当前即可用) 或 [**如何发布 Release**](#如何发布-release让一行安装生效)。

安装脚本会把可执行文件放到 `~/.opencode/bin`(Windows 为 `%USERPROFILE%\.opencode\bin`)并自动加入 `PATH`。

---

## macOS

```bash
curl -fsSL https://raw.githubusercontent.com/Vincent-LSA/opencode/dev/install.sh | bash
```

脚本会自动识别 Apple Silicon(arm64)还是 Intel(x64),并处理 Rosetta 转译的情况。安装后打开新终端运行:

```bash
opencode
```

---

## Linux

```bash
curl -fsSL https://raw.githubusercontent.com/Vincent-LSA/opencode/dev/install.sh | bash
```

自动识别 `x64` / `arm64`,并会挑选正确的构建变体:

- **musl**(Alpine 等)→ 自动选 `-musl` 版本
- **老 CPU 不支持 AVX2** → 自动选 `-baseline` 版本

依赖:`curl` 和 `tar`。安装后:

```bash
opencode
```

---

## Windows

在 **PowerShell** 中运行:

```powershell
irm https://raw.githubusercontent.com/Vincent-LSA/opencode/dev/install.ps1 | iex
```

自动识别 `x64` / `arm64`,并在检测到 CPU 不支持 AVX2 时选用 `-baseline` 版本。安装后**打开一个新的终端窗口**(让 PATH 生效)运行:

```powershell
opencode
```

> 如果你用的是 Git Bash / WSL,也可以用上面的 Linux `install.sh` 命令。

---

## 自定义安装选项

三个脚本都支持用环境变量覆盖默认行为:

| 变量 | 作用 | 默认值 |
| --- | --- | --- |
| `OPENCODE_REPO` | 从哪个 `owner/repo` 安装 | `Vincent-LSA/opencode` |
| `OPENCODE_VERSION` | 安装指定版本(如 `1.0.180`) | 最新 Release |
| `OPENCODE_INSTALL_DIR` | 安装目录 | `~/.opencode/bin` |

示例(Linux/macOS,安装指定版本到自定义目录):

```bash
OPENCODE_VERSION=1.0.180 OPENCODE_INSTALL_DIR=/usr/local/bin \
  curl -fsSL https://raw.githubusercontent.com/Vincent-LSA/opencode/dev/install.sh | bash
```

Windows:

```powershell
$env:OPENCODE_VERSION="1.0.180"; irm https://raw.githubusercontent.com/Vincent-LSA/opencode/dev/install.ps1 | iex
```

---

## 从源码构建(当前即可用)

如果 fork 还没有发布 Release,可以直接从源码编译出独立二进制。三个系统步骤相同,只需先安装 [Bun](https://bun.sh)。

```bash
git clone https://github.com/Vincent-LSA/opencode.git
cd opencode
bun install
bun run --cwd packages/opencode build --single   # 只编译当前平台,产出更快
```

编译好的二进制在:

- macOS / Linux:`packages/opencode/dist/opencode-<平台>/bin/opencode`
- Windows:`packages\opencode\dist\opencode-<平台>\bin\opencode.exe`

把它复制到 `PATH` 下即可,例如:

```bash
mkdir -p ~/.opencode/bin
cp packages/opencode/dist/opencode-*/bin/opencode ~/.opencode/bin/
export PATH="$HOME/.opencode/bin:$PATH"
opencode
```

> 去掉 `--single` 会为**所有平台**交叉编译(Linux/macOS/Windows 全套),用于制作 Release 产物。

---

## 如何发布 Release,让一行安装生效

一行安装脚本会去 `https://github.com/Vincent-LSA/opencode/releases` 下载名为
`opencode-<os>-<arch>[-baseline][-musl].<ext>` 的文件(Linux 为 `.tar.gz`,macOS/Windows 为 `.zip`)。
所以只要发布一个带这些产物的 Release 即可:

```bash
# 1. 交叉编译全平台二进制
bun run --cwd packages/opencode build

# 2. 把每个 dist/opencode-<平台>/bin 里的二进制打包成对应的压缩包
#    （Linux 用 tar.gz，macOS/Windows 用 zip），命名成上面的规则

# 3. 用 gh 创建 Release 并上传全部压缩包
gh release create v1.0.0 ./dist-archives/opencode-*.{tar.gz,zip} \
  --repo Vincent-LSA/opencode --title v1.0.0 --generate-notes
```

发布完成后,前面三个系统的一行命令就能正常工作了。

---

## 其他方式(官方上游 opencode)

以下命令安装的是**官方上游 `opencode`**(非本 fork),仅供参考:

```bash
npm i -g opencode-ai@latest        # npm / bun / pnpm / yarn
brew install anomalyco/tap/opencode # macOS / Linux
scoop install opencode              # Windows
```

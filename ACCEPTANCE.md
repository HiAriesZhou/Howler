# Howler 手动验收清单 / Manual Acceptance Checklist

在一台 macOS 14+ 的 Mac 上，用 Release 中的 `Howler.dmg`（或 `Howler.zip`）逐项验证。每项打 ✅ / ❌ 并备注。
Run on macOS 14+ with the released `Howler.dmg` (or `Howler.zip`). Mark each item ✅ / ❌.

环境 / Environment：macOS 版本 ______ · 芯片 Apple Silicon / Intel · 版本 v______

## 1. 安装与启动 / Install & launch

- [ ] 用 `make dev` 启动开发版。确认菜单栏有 Dev，窗口标题完整显示为 Dev Settings，设置页显示短提交号，没有更新入口，且正式版的模型和快捷键未被继承。
- [ ] 打开模型设置。未检测到本机模型时只显示接口密钥设置。检测到模型时可切换到 Subscription，切回后保留两边的配置。
- [ ] 在订阅和接口密钥设置中检查模型。确认 Checking…、Ready 和 Check failed 都紧跟模型名称，与 Check 按钮同排。失败详情仍显示在下方。使用较长的模型名时，状态和按钮仍完整可见。
- [ ] 没有接口密钥配置时，默认显示 Copy Setup Prompt 和 Configure Manually。点击 Configure Manually 后在页内展开服务商、模型和密钥字段，点 Cancel 返回。用 Custom 输入自定义地址和请求格式。确认切回 Subscription 保留原配置，更换服务商需要新密钥。
- [ ] 使用订阅时，用配置提示词准备接口配置，再填密钥并点 Save & Check。准备配置、取消编辑和检查失败后，原订阅仍能回复。检查成功后才切换模型，状态显示 Ready。手动配置也遵循同样的切换规则。

- [ ] 打开 `Howler.dmg`：窗口中有 Howler 与 Applications 快捷方式，拖入后可推出磁盘映像
- [ ] 安装后直接双击即可打开，没有 Gatekeeper 警告；`spctl --assess --type execute -vv /Applications/Howler.app` 显示 `source=Notarized Developer ID`
- [ ] 菜单栏出现图标；**Dock 中没有图标**；⌘Tab 中不出现
- [ ] 首次启动（未配置）自动弹出 Settings 窗口
- [ ] Finder、DMG 中的 Howler.app 显示羽毛笔火漆图标（不是空白应用图标）
- [ ] 菜单栏图标为羽毛笔，随浅色 / 深色菜单栏变色；菜单包含 Open Howler、Settings、Check for Updates、Send Feedback、Quit Howler，均无图标、无快捷键，文字共用左侧起点且完整显示，无尾部省略号；菜单不含 Capture and Explain；Quit 可正常退出

## 2. 全局快捷键与面板 / Hotkey & panel

- [ ] 在任意应用（Finder、Safari、全屏应用）中按 ⌥H 呼出信纸，位于当前屏幕上方居中。纸面和火漆首帧就完整可见，背景文字不透进纸面。
- [ ] 信纸已聚焦时再按 ⌥H：暂时收起；再次呼出恢复原对话、草稿及排队问题
- [ ] 在长回答生成期间观察信纸：顶部和左右位置不变，纸面随内容向下展开到 560 点上限（或屏幕底边）后停止，超出内容在纸内滚动；收起再打开保持展开后的高度。用户手动调整高度后，再发长问题不再自动改高。
- [ ] 把信纸拖到屏幕四边，允许阴影或部分纸面超出屏幕；松手不回弹，后续收到回答也不把窗口拉回屏幕内。内容不变时，收起重开、截图成功或取消后，仍保持相同位置和尺寸。拔掉显示器导致信纸离开可用屏幕时，信纸回到可见区域。按 Esc 关闭后打开新信，恢复默认位置和大小。
- [ ] 从纸面顶部、侧边留白、页脚和空信纸中部可拖动窗口。拖动输入框或正文中的文字仍选中文字；滚动正文、点击火漆和附件仍有效。
- [ ] 从纸面四边或四角拖动可调整宽高，方向光标与拖动方向一致，对边保持原位。只改宽度时，回答重新换行并在自动上限内按需展开高度；手动改高后保持所选高度。
- [ ] 在有长回答的信纸上，从任意边或角向内拖到最小。聊天纸面不小于 480 × 300 点（可用屏幕本身更小时除外）。手动缩短信纸后，再展开附件或积累几条排队问题，窗口不变高，输入框和页脚仍可用，附件、排队问题和正文可以在纸内滚动。
- [ ] 信纸出现时输入框自动获得焦点，可直接输入；前台应用不会被切走（菜单栏仍显示原应用名）
- [ ] 中文输入法：可正常输入拼音选词；选词过程中按 Esc 只取消组字，不关闭信纸
- [ ] ⌘V / ⌘C / ⌘A / ⌘Z 在输入框中可用
- [ ] 信纸右下角没有火苗按钮。按 Esc 立即关闭并清空对话，不播放动画。点击纸外或阴影只交出焦点，回答继续；其他应用中的 Esc 不影响信纸。
- [ ] 在羽毛笔思考或书写时按 Esc，再立即按 ⌥H，显示空白新信，不出现旧回复。
- [ ] 从菜单或火漆印打开 Settings：信纸直接收起并保留会话；从菜单打开信纸只唤回，不反向收起
- [ ] 多显示器：在鼠标所在屏幕上弹出
- [ ] 未配置时，信纸显示 “This parchment has no ink yet.” 与 “Open Settings” 按钮，点击打开设置

## 2a. 信纸交互 / Letter interactions

- [ ] 空白信纸：毛边、纤维纹理、中间折痕；左上角为当前模型服务的深红火漆印（蜡滴、下陷压印、浮雕字母、高光）；中间有花体提示
- [ ] 未安装楷体、宋体等可下载字体时：信纸仍正常打开并显示文字，不触发字体下载或授权窗口；离线亦可打开
- [ ] 系统为深色模式时纸张变暗为“烛光”色，文字与占位符仍为深色墨水
- [ ] 右上角为淡色虚线圆圈 “+ Attach”；点击弹出菜单：Paste from Clipboard、Capture and Explain…
- [ ] 复制一段文字后选择 Paste from Clipboard：右上角压上琥珀色火漆印（刻符文、文档图标），下方写 “Pasted text / N chars”；输入框**不**包含这段文字
- [ ] 复制一张图片（如在预览中 ⌘C）后在输入框按 ⌘V：封成 “Pasted image / 宽×高” 火漆印（图片图标）
- [ ] 在 Safari / Chrome 里对图片「拷贝图像」后按 ⌘V：封成图片附件，不把链接粘进输入框
- [ ] 在访达里拷贝一个图片文件（PNG、JPEG、HEIC）后按 ⌘V：封成图片附件；拷贝非图片文件时照旧粘贴文件名
- [ ] 在 Word / 备忘录里拷贝一段文字后按 ⌘V：仍按文字处理，不变成图片
- [ ] 向输入框粘贴 280 字以上、或 3 行以上（如复制的一段回答）的文本：文本不留在输入框，变成 “Pasted text” 火漆印；一两行的短文本照常进入输入框
- [ ] 输入框支持行内换行：按 ⇧↩ 或 ⌥↩ 插入真正换行且不发送；按 ↩ 发送并保留消息中的换行；中文输入法选字时按 ⇧↩ / ↩ 不误换行或误发送；最多显示 4 行，更多内容在框内滚动，信纸不被撑高；发送后的问题正文保留换行显示
- [ ] 剪贴板为空时选择 Paste from Clipboard：显示 “There's no text or picture on the clipboard.”
- [ ] Capture and Explain…（首次）：提示到“录屏与系统录音”中允许 Howler；允许后再次选择：信纸让开，出现十字准星，拖出区域后信纸带着原对话回来，自动介绍，无需回车；Esc 取消恢复原状态且不发送
- [ ] 点火漆印：展开预览卡片（文字显示前几行，图片显示缩略图），可 Remove
- [ ] 粘贴附件后输入框为空时按 ↩：发送默认解释请求；截图入口自动发送，普通粘贴不自动发送
- [ ] 带火漆印发送：问题前出现 ✦，回答针对附件内容；文本附件发送后清空，后续图片是否附带由输入框当前选择的目标决定
- [ ] DeepSeek 下带图片发送：请求照常发出；模型能读图则回答图片内容，不能则显示 DeepSeek 返回的错误（Howler 不预先拦截）
- [ ] 不主动粘贴、截屏或按翻译快捷键时，Howler 从不读取剪贴板（macOS 15.4+ 不会弹出“允许粘贴”提示）
- [ ] 点左上角火漆印：在问答（深红）和翻译（青黛）之间切换，输入框占位符跟着变。按住 Control 或右键仍打开原来的菜单，显示 “Written by <模型>” 与 Settings…；页脚显示 “模型 · 主机”
- [ ] 发送后立即出现问题和思考行，慢首包也一样。羽毛笔轻微悬停，2 秒后显示秒数，数字增加时思考文字不移动。
- [ ] 快速替换附件，再收起和重开。火漆只在附件变化时轻压一次，附着状态和按钮始终可见。
- [ ] 回答逐字显现、新字带金色微光；macOS 15+ 羽毛笔停在最后一个字之后；macOS 14 停在段落末尾
- [ ] 最新一轮问题和回答排在旧对话之前，超出纸面的内容在底部渐隐，可向下滚动阅读
- [ ] 书写中向下滚动阅读旧轮次：上方回答变长时所读位置保持不动；主动按回车发送后直接回到顶部
- [ ] 回答写完后出现 ❧ Copy；点击或按 ⌘C（未选中文字时）复制整条回答，显示 ✓ Copied；在输入框或回答里选中一段文字后按 ⌘C，只复制选中的部分
- [ ] 回答写完后，从一段正文中间拖到相邻正文段落中间。两段之间的选区连续高亮，按 ⌘C 只复制所选文字，并保留段落换行。回答仍在写入时，也能跨已写完的相邻正文段落拖选。
- [ ] 多轮对话之间有 ❦ 花饰分隔；停在顶部时排队任务开始仍显示最新一轮，向下阅读旧轮次时自动开始下一轮不打断阅读
- [ ] 系统设置开启“减少动态效果”：火漆不轻压、羽毛笔不摆动、文字随到随显。思考文字和计时仍可读。

## 2b. 截图介绍与排队 / Screenshot introductions and queued replies

以下项目实施后逐项实测；未勾选不表示通过。使用合成截图，不记录私人内容。

- [ ] ⌥⇧H 从任意应用直接框选；完成后立即发送并介绍；重复触发不会出现多个选择器
- [ ] 快捷指令打开 howler://capture：其他 App 在前台时只出现框选，信纸不先挡住屏幕；成功后的介绍与 ⌥⇧H 相同；Esc 不发请求、不留空白窗口；howler://capture?x=1 不触发；Howler 未运行时先启动再框选
- [ ] 没有信纸时取消框选不留空白窗口；有信纸时保留草稿、会话与原可见状态
- [ ] 介绍思考及书写期间输入 Q1、Q2 并回车：介绍完整呈现后才依次回答 Q1、Q2
- [ ] 等待区显示问题与截图关联；空输入时 Edit 撤回，重新提交加入队尾，不覆盖其他草稿
- [ ] 模型生成结束但书写未完成时不抢先回答；收起窗口后队列继续，不依赖动画刷新
- [ ] 英文截图 + 中文回答偏好：介绍和答疑默认中文；明确要求另一语言只覆盖当前轮
- [ ] 跟随系统保留必要简繁信息，不发送地区、完整语言列表或时区；关闭 system/date 仍有效
- [ ] 再截图不改变已有草稿/排队项的图片关联；可显式切换，发送后仍可预览原图
- [ ] 停止或网络错误后暂停队列；Retry 不重复用户轮且替换旧的部分答案；Skip 保留“不完整”标记并继续
- [ ] 模型服务、模型或 Key 改动暂停队列；仅语言和系统指令变动不取消当前项，作用于后续提交任务
- [ ] 按 Esc 关闭后立即再开。旧请求或截图晚到时，新会话没有旧内容；退出后不恢复。
- [ ] 预览中的 Esc 只关闭预览。再次按 Esc 才关闭信纸并清空对话。
- [ ] 截图快捷键可独立录制/重置；与普通/设置快捷键冲突时拒绝或明确提示，保留旧快捷键迁移
- [ ] 普通粘贴、选择复制、输入法组字和 Reduce Motion 不回归

## 2c. 翻译与查词 / Translation and lookup

以下项目实施后逐项实测；未勾选不表示通过。使用合成选区，不记录私人内容。

- [ ] 空白信在问答与翻译间切换：左上角火漆由深红变为青黛，占位符变短；纸面没有语言下拉框、顶部标签或新的提示条。Tab 在输入框聚焦时切换；中文输入法组字时 Tab 和 Esc 都不切换、不关闭
- [ ] Settings › General 有一项 Translate into，默认 English。可选常用语言，也可输入其他名称；重启后保留。Reply language 仍是母语
- [ ] 翻译模式输入一句中文：只返回对应外语译文，没有开场白或例句。输入一句外语：只返回母语译文
- [ ] 输入一个英文单词：只显示词头、一个美式音标（如 `/ɪˈfem.ər.əl/`）和一句简短释义。没有英式音标，没有 “美/英” 标签，没有例句。点击音标用本机美式英语朗读；没有语音时不崩溃、不弹错误
- [ ] 译文出现后继续追问：仍留在这封信里，回答能用到刚才的译文或释义
- [ ] 无选区时 ⌘C 和 ❧ Copy：翻译只复制译文，查词只复制释义。拖选词头和音标后 ⌘C 复制选区。⌘↩ 复制纯净结果并暂时收起，对话还在；⌥H 呼回，Esc 清空
- [ ] Settings › Shortcut 新增 Translate / Look Up，默认 ⌥T。可录制、清空、恢复默认，并与另外三个快捷键冲突检测。空值重启后仍为空
- [ ] 已允许辅助功能时，在其他应用选中一个单词按 ⌥T：不改剪贴板，信纸切到翻译并立即查词。选中三行或 280 字以上的文字：封进琥珀色火漆印并立即翻译。终端等读不到选区的应用：短暂模拟 ⌘C 后剪贴板恢复原内容
- [ ] 未允许辅助功能，或没有选中文字：按 ⌥T 只打开翻译模式的信纸，不弹出系统权限框，不读取剪贴板。启动 Howler 时也不弹出辅助功能权限框
- [ ] ⌥⇧H 截图介绍的行为与以前相同

## 3. 设置 / Settings

- [ ] 设置窗口左上角有关闭和最小化按钮（没有缩放按钮），最小化可用；按 Esc 关闭设置窗口，录制快捷键或输入法组字时 Esc 只取消录制 / 组字
- [ ] 设置窗口标题为 “Howler Settings”，与窗口按钮、General / Prompt / Shortcut 分段控件（图标 + 文字）在同一行且不截断；General 页保留模型、API Key、回答语言、翻译目标、开机启动、更新、反馈、隐私说明；Key 只在 Add Key / Replace Key 密码输入窗口中输入
- [ ] Settings > Shortcut：四个动作只显示快捷键录入及清空/恢复按钮，没有独立开关或雾效；空值显示 Not set，仍可点击录入；清空按钮有可读的辅助功能标签
- [ ] 切换标签：三页同高，只交叉淡入，窗口大小不变；Prompt 页的编辑框填满剩余高度；开启“减弱动态效果”后直接切换；未配置模型时打开设置总是停在 General 页
- [ ] 在 Prompt 编辑框里输入后切到 General 再按 Delete / ⌘A：系统提示词不被改动
- [ ] Check 失败使 General 变高：窗口平滑变高、上边缘不动，Prompt 页编辑框随之变高
- [ ] 未配置：Model 显示问号火漆印、“No model yet”，下方 “Set up a model” 与 Copy Setup Prompt；没有 Check 按钮
- [ ] 已配置：深红火漆印（DeepSeek 为 “D”、Gemini 为 ✦，其他服务为域名首字母）、模型名、“主机 · 格式”，状态为 Ready / Not checked yet / Failed / No API key
- [ ] Copy Setup Prompt：按钮短暂显示 ✓ Copied；提示词包含可执行文件路径与当前配置，要求助手仅配置非敏感参数，然后引导用户回到 General › API Key › Save & Check；不得自动读取剪贴板里的 Key
- [ ] 把提示词交给 Claude Code（或 Codex）：先检查已有配置，保留可用密钥；钥匙串权限错误立即停止，其他错误最多一次有明确原因的修正与重试；不得无限重配或删除密钥
- [ ] Add Key / Replace Key 打开原生密码输入窗口，显示服务主机，不回显旧 Key；取消或关闭后清空输入，保存时禁用重复提交
- [ ] Save & Check 保存到钥匙串后只发一次检查请求；空值或含空白的 Key 不写入，保存失败显示错误并保留旧 Key；编辑期间服务被 CLI 更改时拒绝给新服务保存旧输入
- [ ] 拒绝或取消钥匙串授权：保存弹窗只显示简短结果，不显示 OSStatus 或要求回到当前页面重试；CLI 保留操作和错误码，检查失败覆盖旧的通过状态，且没有发起模型请求
- [ ] 连接检查超过 30 秒仍无可见文本时结束；普通信纸的请求超时不受影响
- [ ] 应用运行时在终端执行 `config set model=…`：设置页与信纸页脚立即显示新模型，状态变为 Not checked yet
- [ ] 同一来源只改模型或 API 路径：Key 保留；更改主机、协议、端口或认证格式：显示 No API key，保存新 Key 前检查只提示添加密钥，不发送请求，也不会把旧 Key 发给新服务
- [ ] 替换 Key 失败且旧钥匙串条目仍在时：旧 Key 仍可用，重启后亦可，检查状态回到 Not checked yet；重试成功后使用新 Key
- [ ] Check 尚未完成时通过 CLI 修改配置或 Key：旧请求完成后不把新配置标为 Ready / Failed；编辑系统指令同样使旧检查失效
- [ ] 服务错误回显提交的 Key（使用合成凭据和测试服务）：界面、CLI 和持久化检查结果中均不出现该 Key，仍保留可读错误原因
- [ ] 点 Check：显示 Checking…，正确配置变为绿色 Ready；在终端执行 `config show` 的 check 一行为 passed
- [ ] 错误 Key 或不存在的模型 → Check：红色 Failed，下方显示服务返回的错误（如 HTTP 401）
- [ ] 打开“钥匙串访问”，搜索 `com.hiarieszhou.howler`：新 Key 的账户名以 `api-key:` 开头，并绑定服务来源；升级保留的旧 Key 可以仍使用 `api-key`，不会被新来源复用
- [ ] 从配置了服务商的旧版本升级：首次启动后原服务商、模型与 Key 自动迁移，设置页直接显示该模型（状态 Not checked yet），发送可用
- [ ] 退出并重启应用：模型服务、Key、快捷键仍然有效
- [ ] 从 v0.1.8 / v0.1.9 升级：没录制过快捷键的，升级后恢复为 ⌥H；录制过其他快捷键的保持不变
- [ ] Open Settings 默认 ⌥,，可录制新组合并即时生效，重启后保留；旧组合不再打开设置，菜单仍可打开设置
- [ ] 四个已配置快捷键互相检查冲突；清空后释放原组合供其他动作使用；恢复默认若冲突则提示并保留当前值（包括空值）
- [ ] 录制任一快捷键期间暂停全部全局快捷键，Esc 取消录制，切换标签页或窗口失焦结束录制；设置快捷键被其他应用占用时显示提示
- [ ] 从 v0.1.4 升级：没改过快捷键（或曾点过 ↺ 恢复 ⌥Space）的，升级后跟随默认快捷键；录制过其他快捷键的保持不变；升级后再特意录制 ⌥Space，重启后仍是 ⌥Space

### 3a. 命令行 / Command line

`H=/Applications/Howler.app/Contents/MacOS/Howler`

- [ ] `$H help`、`$H config schema` 输出用法与全部字段、预设、格式；不启动菜单栏图标
- [ ] `$H config set model=x`（未配置时）：报缺少 format、base-url，退出码 1
- [ ] `$H config set api-key=sk-…`：拒绝，提示用 `--stdin` / `--env` / `--file`
- [ ] `$H config set api-key --stdin` 直接在终端运行（无管道）：拒绝并给出 `pbpaste | …` 用法
- [ ] `$H config set 'body={"messages":[]}'`、`'headers={"Authorization":"x"}'`、`base-url=http://example.com`：均被拒绝并说明原因
- [ ] `$H config set preset=deepseek 'body={"thinking":{"type":"disabled"}}'` 后 `$H config show`：显示 endpoint、body；api-key 显示 record present; access not verified / no record detected，不把记录存在当作连接成功
- [ ] `$H check --verbose`：打印请求 URL、请求头（认证头为 `••••`）与请求体，失败时显示 HTTP 状态与错误
- [ ] 本机 Ollama 等：`$H config set format=chat-completions base-url=http://localhost:11434/v1 model=<本地模型>` 后 `check` 通过，信纸可正常流式回答
- [ ] `$H config reset`：配置与 Key 被删除，设置页回到 “No model yet”

### 3b. 通用 / General

- [ ] Shortcut → Open Howler：点按钮后按 ⌃⌥K，⌃⌥K 可呼出、⌥H 不再响应；录制中按 Esc 取消
- [ ] Shortcut → Capture and Explain 默认 ⌥⇧H；清空后不再通过快捷键触发截图，Attach 中的手动截图仍可用，正在框选的截图和已有回答不受影响；重启后仍为空
- [ ] 四个录入框都支持录制时按 Delete 清空、Esc 取消；空值不显示注册失败警告；清空 Open Howler / Open Settings 后仍能从菜单打开
- [ ] Keyboard shortcut：只含 ⇧ 的组合提示需加 ⌘/⌥/⌃；⌘V、⌘C、⌘Space 等系统快捷键被拒绝；被其他应用占用时显示红色提示；点 ↺ 恢复 ⌥H
- [ ] Keyboard shortcut：开始录制后切到其他窗口或关闭设置窗口，录制自动结束，原快捷键恢复可用
- [ ] General → Launch at login：打开后注销重新登录，Howler 自动启动（若提示需批准，按提示到“登录项”中允许）

### 3c. 系统提示词 / System prompt

- [ ] 首次打开 Prompt 页：System Prompt 标题旁为灰色 ↺ Reset，下方显示 🔒 `Current date: <今天的 UTC 日期> (UTC).`（不可编辑），下方是完整的建议指令；底部说明 “Suggested for the letter…”
- [ ] 修改指令：Reset 变为蓝色可点，底部变为 “Edited. Leave it empty to turn the system prompt off…”；关闭再打开设置、重启应用后修改仍在
- [ ] 点 Reset：恢复建议指令，Reset 变灰；把指令改回与建议完全相同的文字，Reset 同样变灰
- [ ] 清空指令：日期一行变为 “Off: nothing is sent, not even the date.”；`$H check --verbose` 的请求里没有任何系统提示词；恢复建议后，请求体首条为 system 消息（Anthropic 为 `system`，Gemini 为 `systemInstruction`），内容为日期 + 指令
- [ ] `$H config show` 的 prompt 一行显示 suggested / your instructions / off
- [ ] 问 “2026 GitHub Universe 总结” 之类训练截止之后的事：回答不再断言“尚未举办”，而是说明可能没有相关数据
- [ ] 让模型对比几样东西：回答不用 `|` 表格（信纸会把表格显示成原样符号）

### 3e. 反馈 / Feedback

- [ ] 菜单 “Send Feedback”（无图标）、设置页 General 卡片里的 “Feedback” 一行（Send Feedback… 按钮）：在浏览器打开 GitHub 新建 issue 页，使用 “反馈 Feedback” 模板，Howler 版本（如 0.1.11 (12)）、macOS 版本（如 26.5.2 (25F84)）、芯片架构已填好
- [ ] 不点击时不访问任何网址

### 3d. 更新 / Updates

- [ ] 菜单含 “Check for Updates…”；General 页有 “Check for updates automatically” 一行，只有一个开关；无新版时右下角显示当前版本，有新版时原位只显示 “Update” 按钮，不同时显示版本号与更新文案
- [ ] 首次装 0.1.7 后第二次启动：Sparkle 询问是否自动检查；选择后开关状态一致
- [ ] 点 Check for Updates…（已是最新）：提示已是最新版本；窗口在前台
- [ ] 后台检查发现新版本：菜单栏羽毛笔右下角显示静态小圆点，菜单变为 “Update to Howler <版本>…”，悬停和辅助功能描述包含当前及可用版本；设置右下角只显示蓝色 “Update”，悬停说明目标版本及重启
- [ ] 点击设置或菜单里的升级入口，直接下载、校验、安装并重启，无需再次点击安装确认；期间显示 Sparkle 原生进度并可取消下载；系统要求的安装授权仍正常显示
- [ ] 仅打开菜单不清除圆点；开始升级或更新会话结束后清除；启动时已有待查看更新也能立即显示圆点；取消、失败后不沿用本次安装授权
- [ ] 手动检查仍显示 Sparkle 标准更新窗口；仅信息通知和主要版本升级保留标准确认，不触发一键安装
- [ ] 浅色、深色及 1× / Retina 下圆点可辨识、不遮挡羽毛笔；Reduce Motion 下无动画；长版本号不截断或挤出设置窗口
- [ ] 无更新或离线检查失败时不产生圆点；检查暂不可用时保留已有提醒并禁用更新入口
- [ ] 安装更新后重启：版本号更新，`$H check` 不要求输入登录密码（钥匙串授权保留），录屏权限保留
- [ ] 改坏 appcast 里的签名：下载后拒绝安装，版本不变
- [ ] 关闭自动检查：之后不再请求 appcast.xml
- [ ] 发布 tag 后 Release 附件含 `appcast.xml`，其中 `sparkle:version` 为 BUILD_NUMBER、下载地址指向本版本的 Howler.zip

## 4. 各服务真实流式 / Per-service real streaming

- [ ] 在设置选择本机 Magpie 图片模型，用合成截图提问。回答途中按 Esc 关闭，再开新信。检查取消记录、新信内容、用量日志及图片缓存。切回原服务后确认原配置可用。

对每个预设：用 `config set preset=…` 写入并保存 Key、`check` 通过后，呼出面板，发送下列提示词。
For each preset: `config set preset=…`, save a key, pass `check`, open the panel, send the prompts below.

提示词 / Prompts：
1. `用三段话介绍一下 SSE（Server-Sent Events）`（长回答，观察**逐字流式**而不是一次性出现）
2. `再用一句话总结`（验证**多轮上下文**：回答应基于上一条）
3. `写一个 Swift 函数计算斐波那契数，并用列表说明复杂度`（验证 Markdown：代码块、复制按钮、列表、加粗）

| 预设 | ✓ check | 1. 流式 | 2. 多轮 | 3. Markdown | 停止按钮 | 备注（模型） |
| --- | --- | --- | --- | --- | --- | --- |
| OpenAI | | | | | | |
| Anthropic | | | | | | |
| Google Gemini | | | | | | |
| xAI | | | | | | |
| DeepSeek | | | | | | |
| OpenRouter | | | | | | |

额外 / Extra：
- [ ] DeepSeek 使用会输出推理内容的模型（如 `deepseek-v4-pro`）：只显示最终回答，不显示推理内容
- [ ] OpenRouter 使用其他模型（如 `anthropic/claude-sonnet-5.5` 或任一可用模型）正常流式
- [ ] 生成中点击 ⏹：立即停止，已生成内容保留，可继续提问
- [ ] 用很小的输出上限或长回答触发截断：回答保留，下方显示 “The reply was cut off…”（OpenAI 兼容 / Anthropic / Gemini 各验证一家）
- [ ] 回答中途断网：已写内容保留，显示 “The connection closed before the reply finished…”

## 5. 会话与隐私 / Session & privacy

- [ ] 关闭面板后再打开：对话已清空
- [ ] 生成过程中关闭面板：请求被取消，再打开为空白，不会出现旧回答
- [ ] `~/Library/Containers`、`~/Library/Application Support`、`~/Library/Caches` 中没有 Howler 的对话文件
- [ ] UserDefaults 只持久化模型配置、密钥归属与配置版本元数据、检查结果、系统指令、快捷键及更新偏好；其中没有 API Key 或对话内容
- [ ] Console.app 中按进程 Howler 过滤，发送消息时没有对话内容日志

## 6. 错误处理 / Errors

- [ ] 断网后发送：面板内显示红色错误信息，不崩溃
- [ ] Key 失效（在服务商后台删除）后发送：显示服务商返回的错误信息
- [ ] 快捷键被其他应用占用时：菜单与设置中显示提示，通过菜单 Open 仍可使用

## 7. 改名 / Rename

- [ ] 修改 `app.config` 中 `APP_NAME="AskBox"` 后 `make app`：得到 `build/stage.noindex/AskBox.app` 与 `build/AskBox.zip`，菜单项、设置窗口标题均显示 AskBox

## 8. 发布 / Release

- [ ] 递增 `VERSION` 和 `BUILD_NUMBER`，推送匹配的附注 tag：发布工作流（`.github/workflows/release.yml`）完成测试、签名和公证后创建正式 Release，附上 `Howler.zip`、`Howler.dmg` 与 `appcast.xml`，并同步发起 Homebrew Tap 更新 PR
- [ ] tag 构建缺少 Developer ID 证书时失败，不发布 ad-hoc 包；本地构建和分支手动验证构建仍允许 ad-hoc 签名
- [ ] 推送不一致的 tag：发布工作流的 “Publish release” 步骤失败并说明原因

- [ ] 旧截图开关关闭的配置升级后迁移为空快捷键；重新录入或恢复默认后重启，不会被旧开关再次停用

## 9. 官网 / Website

- [ ] 在桌面和窄屏浏览器中检查中英文、深浅色：首页余烬信使完整显示，背景透明，下载按钮可用，无横向溢出；点击演示链接能到达信纸区域，书写、燃烧和语言切换正常
- [ ] 书写、告别、思考形态分别出现在羊皮纸、阅后即焚、模型配置介绍的角落；桌面和窄屏下均不遮挡正文、截图或控件

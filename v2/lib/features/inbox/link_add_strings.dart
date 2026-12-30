export 'package:bookmarkhub_android/domain/link_add/link_add_models.dart'
    show itemPlaceholderTitle;

// ── 文案（按 #206 登记在 copy/ 里的 key 名引用，文本与 ui-strings.csv 一致）──

/// `link.add.title`：收藏箱入口按钮。
const String linkAddTitle = '添加链接';

/// `link.add.placeholder`：粘贴输入框占位。
const String linkAddPlaceholder = '粘贴链接，或直接粘贴平台的分享文本';

/// `link.add.no_url`：输入里没有链接。
const String linkAddNoUrl = '没有在这段文字里找到链接';

/// `link.add.not_http`：不是 http(s) 链接。
const String linkAddNotHttp = '只支持 http 或 https 链接';

/// `link.add.recognized`：识别出平台（{平台}）。
const String linkAddRecognized = '已识别为 {平台}';

/// `link.add.unrecognized`：认不出平台。
const String linkAddUnrecognized = '没识别出平台，已按「手动添加」保存';

/// `link.add.duplicate`：已经收藏过。
const String linkAddDuplicate = '这条已经在收藏箱里了';

/// `link.add.go_existing`：跳到已有条目。
const String linkAddGoExisting = '去看看';

/// `link.add.done`：添加完成（{title}）。
const String linkAddDone = '已添加：{title}';

/// `link.add.pending_title`：标题待补。
const String linkAddPendingTitle = '标题待补';


/// `btn.cancel`：通用次按钮「取消」。
///
/// 按 #206 登记的 key 引用，不写局部字面量——界面上的字都要能在文案库里找到。
const String btnCancel = '取消';

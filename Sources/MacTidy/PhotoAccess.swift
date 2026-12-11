import Foundation

/// 照片图库访问的总开关。
///
/// 开发调试阶段默认关闭：不读取 `~/Pictures`、不弹 TCC 授权框、
/// 不申请照片库 entitlement。用户在测试中选择"不允许读取照片库"时，
/// 应用的行为应当是不去碰它，而不是降级成一个空面板。
///
/// 需要时可用环境变量临时打开：
///     MACTIDY_PHOTO_ACCESS=1 open -a MacTidy
enum PhotoAccess {
    /// 默认关闭，不论 Debug 还是 Release。
    /// 照片读取属于隐私敏感功能，改为用户显式开启后才启用。
    static let defaultEnabled: Bool = false

    /// 最终生效值，允许环境变量覆盖，便于临时验证照片相关界面。
    static var isEnabled: Bool {
        if let raw = ProcessInfo.processInfo.environment["MACTIDY_PHOTO_ACCESS"] {
            return ["1", "true", "yes"].contains(raw.lowercased())
        }
        return defaultEnabled
    }

    /// 关闭时向用户解释原因，避免看起来像功能损坏。
    static let disabledExplanation = """
        照片图库读取已在开发调试构建中停用。

        当前构建不会访问 ~/Pictures，也不会请求照片库权限，
        因此照片体积与资产统计暂不显示。其余「可清理项」等功能不受影响。

        如需临时启用，请在终端用环境变量启动：
            MACTIDY_PHOTO_ACCESS=1 open -a MacTidy
        """
}

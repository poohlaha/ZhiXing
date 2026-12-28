import UIKit

/// 顶部导航栏动效工具（复刻视频中「01 弹性下划线」与「02 边缘渐隐」）
enum TopNavMotion {
    private static var lastRebuiltFrames: [String: CGRect] = [:]

    /// 为「每次切换重建 StackView」的标签栏记录上一次下划线位置并播放弹性下划线动画
    static func animateRebuiltUnderline(
        _ line: UIView,
        in container: UIView,
        key: String,
        duration: TimeInterval = 0.44
    ) {
        container.layoutIfNeeded()
        let toFrameInContainer = line.convert(line.bounds, to: container)
        guard toFrameInContainer.width > 0 else { return }
        let prevInContainer = lastRebuiltFrames[key]
        lastRebuiltFrames[key] = toFrameInContainer
        guard let prev = prevInContainer, abs(prev.midX - toFrameInContainer.midX) > 1 else {
            return
        }
        let localFrom = container.convert(prev, to: line.superview ?? container)
        animateElasticUnderline(line, from: localFrom, to: line.frame, duration: duration)
    }

    /// 连续阻尼弹簧响应函数（0 → 1，支持欠阻尼与临界阻尼）
    private static func springProgress(t: Double, omega: Double, zeta: Double) -> Double {
        if zeta < 1.0 {
            let wd = omega * sqrt(1.0 - zeta * zeta)
            let decay = exp(-zeta * omega * t)
            return 1.0 - decay * (cos(wd * t) + (zeta * omega / wd) * sin(wd * t))
        } else {
            let decay = exp(-omega * t)
            return 1.0 - decay * (1.0 + omega * t)
        }
    }

    /// 01 弹性下划线：使用 36 帧连续双弹簧物理采样驱动 position.x 与 bounds.size.width。
    /// 前沿采用硬欠阻尼弹簧（快速冲出微过冲），后沿采用软临界阻尼弹簧（丝滑跟上收拢），
    /// 彻底消除分段关键帧的顿挫感，且不被 Auto Layout 刷新打断。
    static func animateElasticUnderline(
        _ line: UIView,
        from fromFrame: CGRect,
        to toFrame: CGRect,
        duration: TimeInterval = 0.46
    ) {
        let travel = abs(toFrame.midX - fromFrame.midX)
        guard travel > 1 else { return }

        let movingRight = toFrame.midX >= fromFrame.midX
        let samples = 36
        var posValues: [CGFloat] = []
        var widthValues: [CGFloat] = []
        var keyTimes: [NSNumber] = []
        posValues.reserveCapacity(samples + 1)
        widthValues.reserveCapacity(samples + 1)
        keyTimes.reserveCapacity(samples + 1)

        let fromLeft = fromFrame.minX
        let fromRight = fromFrame.maxX
        let toLeft = toFrame.minX
        let toRight = toFrame.maxX

        for i in 0 ... samples {
            let u = Double(i) / Double(samples)
            let physT = u * 0.62
            let fast = springProgress(t: physT, omega: 20.0, zeta: 0.62)
            let slow = springProgress(t: physT, omega: 11.5, zeta: 0.90)

            let leftP = movingRight ? slow : fast
            let rightP = movingRight ? fast : slow

            let curLeft = fromLeft + (toLeft - fromLeft) * CGFloat(leftP)
            let curRight = fromRight + (toRight - fromRight) * CGFloat(rightP)

            let rawW = max(toFrame.width * 0.85, curRight - curLeft)
            let maxW = min(max(toFrame.width, travel + toFrame.width * 0.6), toFrame.width * 3.0)
            let clampedW = min(rawW, maxW)
            let centerX = (curLeft + curRight) * 0.5

            posValues.append(centerX)
            widthValues.append(clampedW)
            keyTimes.append(NSNumber(value: u))
        }

        // 确保末帧精准落定到目标位置与宽度
        posValues[samples] = toFrame.midX
        widthValues[samples] = toFrame.width

        line.layer.removeAnimation(forKey: "elastic_pos_x")
        line.layer.removeAnimation(forKey: "elastic_bounds_w")

        let posAnim = CAKeyframeAnimation(keyPath: "position.x")
        posAnim.values = posValues
        posAnim.keyTimes = keyTimes
        posAnim.duration = duration
        posAnim.calculationMode = .linear

        let widthAnim = CAKeyframeAnimation(keyPath: "bounds.size.width")
        widthAnim.values = widthValues
        widthAnim.keyTimes = keyTimes
        widthAnim.duration = duration
        widthAnim.calculationMode = .linear

        line.layer.add(posAnim, forKey: "elastic_pos_x")
        line.layer.add(widthAnim, forKey: "elastic_bounds_w")
    }

    /// 02 边缘渐隐：为横向可滚动标签栏添加左右边缘透明渐隐遮罩（滚动到头自动取消对应侧渐隐）
    static func applyEdgeFade(to scrollView: UIScrollView, fadeWidth: CGFloat = 24) {
        let w = scrollView.bounds.width
        let h = scrollView.bounds.height
        guard w > fadeWidth * 2, h > 0 else {
            scrollView.layer.mask = nil
            return
        }

        let contentW = scrollView.contentSize.width
        guard contentW > w + 2 else {
            scrollView.layer.mask = nil
            return
        }

        let offsetX = scrollView.contentOffset.x
        let showLeftFade = offsetX > 4
        let showRightFade = offsetX + w < contentW - 4

        let maskLayer: CAGradientLayer
        if let existing = scrollView.layer.mask as? CAGradientLayer {
            maskLayer = existing
        } else {
            maskLayer = CAGradientLayer()
            maskLayer.startPoint = CGPoint(x: 0, y: 0.5)
            maskLayer.endPoint = CGPoint(x: 1, y: 0.5)
            scrollView.layer.mask = maskLayer
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        maskLayer.frame = CGRect(x: offsetX, y: 0, width: w, height: h)
        let ratio = min(0.22, fadeWidth / w)
        let leftColor = (showLeftFade ? UIColor.clear : UIColor.black).cgColor
        let rightColor = (showRightFade ? UIColor.clear : UIColor.black).cgColor
        let solid = UIColor.black.cgColor
        maskLayer.colors = [leftColor, solid, solid, rightColor]
        maskLayer.locations = [
            0.0,
            NSNumber(value: Double(ratio)),
            NSNumber(value: Double(1.0 - ratio)),
            1.0,
        ]
        CATransaction.commit()
    }
}

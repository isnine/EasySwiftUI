# iOS 系统相册选择模式 UI 分析

## 概述

当用户在 iOS 系统相册中点击"选择"按钮后，界面会进入选择模式。本文档分析该模式下的 UI 元素布局和交互。

---

## 顶部工具栏（右上角红框区域）

进入选择模式后，右上角显示一组 Liquid Glass 风格的按钮组：

| 按钮 | 图标 | 功能 |
|------|------|------|
| 筛选按钮 | `line.3.horizontal.decrease` (三条横线) | 筛选/排序照片 |
| 更多操作按钮 | `ellipsis` (三个点 ···) | 显示更多操作菜单 |
| 关闭/取消按钮 | `xmark` (X) | 退出选择模式 |

### 设计特点

1. **按钮组合**：三个按钮组合在一起，形成一个连续的 Glass Effect 胶囊形状
2. **视觉风格**：采用 iOS 26 Liquid Glass 设计语言，半透明毛玻璃效果
3. **交互反馈**：每个按钮都是独立可点击的，使用 `.interactive()` 效果

---

## 底部工具栏（底部红框区域）

选择模式下，底部出现固定的操作工具栏：

| 位置 | 元素 | 图标/文字 | 功能 |
|------|------|-----------|------|
| 左侧 | 分享按钮 | `square.and.arrow.up` | 分享选中的照片 |
| 中间 | 状态文字 | "选择项目" | 显示当前状态或已选数量 |
| 右侧 | 删除按钮 | `trash` | 删除选中的照片 |

### 设计特点

1. **布局**：水平排列，左右对称，中间显示状态
2. **状态变化**：
   - 未选择时：显示 "选择项目"
   - 选择后：显示 "已选择 X 项"
3. **按钮状态**：
   - 未选择照片时：分享和删除按钮置灰（disabled）
   - 选择照片后：按钮激活可用
4. **视觉风格**：同样采用 Liquid Glass 效果，与顶部工具栏风格一致

---

## 实现要点

### SwiftUI 代码结构建议

```swift
// 顶部工具栏 - 选择模式
HStack(spacing: 0) {
    Button { /* 筛选 */ } label: {
        Image(systemName: "line.3.horizontal.decrease")
    }
    
    Button { /* 更多 */ } label: {
        Image(systemName: "ellipsis")
    }
    
    Button { /* 关闭 */ } label: {
        Image(systemName: "xmark")
    }
}
.glassEffect(.regular.interactive(), in: .capsule)

// 底部工具栏
HStack {
    Button { /* 分享 */ } label: {
        Image(systemName: "square.and.arrow.up")
    }
    .disabled(selectedItems.isEmpty)
    
    Spacer()
    
    Text(selectedItems.isEmpty ? "选择项目" : "已选择 \(selectedItems.count) 项")
    
    Spacer()
    
    Button { /* 删除 */ } label: {
        Image(systemName: "trash")
    }
    .disabled(selectedItems.isEmpty)
}
.glassEffect(.regular, in: .capsule)
```

---

## 交互流程

1. 用户点击"选择"按钮 → 进入选择模式
2. 顶部工具栏变化：原来的按钮被替换为筛选、更多、关闭按钮组
3. 底部出现操作工具栏
4. 用户点击照片进行选择 → 底部文字更新，按钮激活
5. 用户点击 X 或完成操作 → 退出选择模式

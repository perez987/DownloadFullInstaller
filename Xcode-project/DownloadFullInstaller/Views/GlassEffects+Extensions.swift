//
//  GlassEffects+Extensions.swift
//
//  Swift 6 / macOS 26 Tahoe glass-style UI helpers
//

import SwiftUI

struct GlassBackground: View {
    var body: some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            .overlay {
                LinearGradient(
                    colors: [
                        .blue.opacity(0.12), .purple.opacity(0.06),
                        .mint.opacity(0.10),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            .ignoresSafeArea()
    }
}

extension View {
    /// Applies the macOS 26+ glass card effect with a rounded rectangle shape.
    /// Falls back to a subtle material background on earlier systems.
    @ViewBuilder
    func glassCard(cornerRadius: CGFloat = 10) -> some View {
        if #available(macOS 26.0, *) {
            glassEffect(
                .regular,
                in: RoundedRectangle(cornerRadius: cornerRadius)
            )
        } else {
            background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(.thinMaterial)
            )
        }
    }

    /// Applies a subtle macOS 26+ glass effect.
    /// Falls back to a thin material background on earlier systems.
    func glassSubtle(cornerRadius: CGFloat = 8) -> some View {
        glassCard(cornerRadius: cornerRadius)
    }
}

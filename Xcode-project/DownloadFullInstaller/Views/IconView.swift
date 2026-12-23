//
//  IconView.swift
//
//  Created by Armin Briegel on 2021-06-16
//

import SwiftUI

struct IconView: View {
    @ObservedObject var product: Product

    var body: some View {
        OSIcon(
            name: nameOS[product.darwinVersion] ?? "macOS",
            isBeta: product.title?.lowercased().contains("beta") == true
        )
    }
}

/// OS icon with a "beta" label placed over it for beta releases
struct OSIcon: View {
    let name: String
    let isBeta: Bool

    var body: some View {
        ZStack(alignment: .center) {
            Image(name)
                .resizable(resizingMode: .stretch)
                .aspectRatio(contentMode: .fit)
                .foregroundColor(Color.blue)

            if isBeta {
                Text(" beta ")
                    .font(.headline)
                    .foregroundColor(.white)
                    .background(Color.blue.opacity(0.8))
                    .rotationEffect(.degrees(-45))
            }
        }
        .frame(width: 50.0, height: 50.0, alignment: .center)
    }
}

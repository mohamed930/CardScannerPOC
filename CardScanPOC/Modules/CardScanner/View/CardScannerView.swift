//
//  CardScannerView.swift
//  CardScanPOC
//
//  Created by Mohamed Ali on 12/12/2026.
//

import SwiftUI

struct CardScannerView: View {
    
    @ObservedObject var viewModel: CardScannerViewModel
    
    var body: some View {
        Text(/*@START_MENU_TOKEN@*/"Hello, World!"/*@END_MENU_TOKEN@*/)
    }
}

#Preview {
    CardScannerView(viewModel: CardScannerViewModel())
}

//
//  CardScannerViewController.swift
//  CardScanPOC
//
//  Created by Mohamed Ali on 12/12/2026.
//

import UIKit
import SwiftUI

class CardScannerViewController: UIViewController {
    
    @ObservedObject var viewModel: CardScannerViewModel
    
    init(viewModel: CardScannerViewModel) {
        self.viewModel = viewModel
        
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()

        addHosting(CardScannerView(viewModel: viewModel))
    }
}

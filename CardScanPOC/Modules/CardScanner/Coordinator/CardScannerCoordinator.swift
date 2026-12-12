//
//  CardScannerCoordinator.swift
//  CardScanPOC
//
//  Created by Mohamed Ali on 12/12/2026.
//

import UIKit

class CardScannerCoordinator: BaseCoordinator {
    let navigationController: UINavigationController
    
    init(navigationController: UINavigationController) {
        self.navigationController = navigationController
    }
    
    override func start() {
        let viewmodel = CardScannerViewModel()
        viewmodel.coordinator = self
        let viewController = CardScannerViewController(viewModel: viewmodel)
        navigationController.setViewControllers([viewController], animated: true)
    }
}

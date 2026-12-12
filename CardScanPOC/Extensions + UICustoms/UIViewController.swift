//
//  UIViewController.swift
//  CardScanPOC
//
//  Created by Mohamed Ali on 12/12/2026.
//

import Foundation
import SwiftUI

extension UIViewController {
    
    func addHosting<Content: View>(_ swiftUI: Content) {
            
        navigationController?.isNavigationBarHidden = true
        
        self.view.backgroundColor = .white
        
        // Create a UIHostingController with the SwiftUI view
        let hostingController = UIHostingController(rootView: swiftUI)

        // Add the hosting controller as a child
        addChild(hostingController)
        view.addSubview(hostingController.view)

        // Set constraints
        hostingController.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            hostingController.view.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            hostingController.view.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            hostingController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hostingController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        // Notify child
        hostingController.didMove(toParent: self)
    }
    
}

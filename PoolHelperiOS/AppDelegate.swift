import UIKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    
    var window: UIWindow?
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        
        window = UIWindow(frame: UIScreen.main.bounds)
        
        let overlayVC = GameOverlayViewController()
        let navController = UINavigationController(rootViewController: overlayVC)
        navController.isNavigationBarHidden = true
        
        window?.rootViewController = navController
        window?.makeKeyAndVisible()
        
        return true
    }
    
    func applicationWillResignActive(_ application: UIApplication) {
        // Pause capture when app goes to background
        if let overlayVC = (window?.rootViewController as? UINavigationController)?.viewControllers.first as? GameOverlayViewController {
            overlayVC.pauseCapture()
        }
    }
    
    func applicationDidBecomeActive(_ application: UIApplication) {
        // Resume capture when app comes to foreground
        if let overlayVC = (window?.rootViewController as? UINavigationController)?.viewControllers.first as? GameOverlayViewController {
            overlayVC.resumeCapture()
        }
    }
}
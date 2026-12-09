import UIKit
import SpriteKit

class GameViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let skView = SKView(frame: view.bounds)
        skView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(skView)

        let scene = GameScene(size: CGSize(width: 360, height: 640))
        scene.scaleMode = .aspectFit
        skView.presentScene(scene)
    }

    override var prefersStatusBarHidden: Bool { true }
}
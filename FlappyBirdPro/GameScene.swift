import SpriteKit
import AVFoundation

struct LevelModel {
    let number: Int
    let title: String
    let price: Int
    var unlocked: Bool
    let targetPipes: Int
    let rewardCoins: Int
    let skyColor: UIColor
    let speed: CGFloat
    let pipeGap: CGFloat
    let movingPipes: Bool
    let coinMultiplier: Int
}

struct SkinModel {
    let id: Int
    let name: String
    let price: Int
    let bodyColor: UIColor
    let wingColor: UIColor
    let beakColor: UIColor
    var unlocked: Bool
}

enum GameState { case start, shop, settings, playing, paused, victory, gameOver }

class ToneGenerator {
    static let shared = ToneGenerator()
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!

    init() {
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        try? engine.start()
    }

    func play(freq: Double, durationMs: Int, volume: Float) {
        let frames = AVAudioFrameCount(44100.0 * Double(durationMs) / 1000.0)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return }
        buffer.frameLength = frames
        let ptr = buffer.floatChannelData![0]
        for i in 0..<Int(frames) {
            let phase = 2.0 * Double.pi * freq * Double(i) / 44100.0
            ptr[i] = Float(sin(phase)) * (volume / 150.0)
        }
        if !engine.isRunning { try? engine.start() }
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if !player.isPlaying { player.play() }
    }
}

class PipePair {
    let topNode: SKNode
    let bottomNode: SKNode
    var x: CGFloat
    var topY: CGFloat
    var bottomY: CGFloat
    let width: CGFloat = 64
    let height: CGFloat = 512
    var moveDir: CGFloat
    var passed = false

    init(x: CGFloat, topY: CGFloat, gap: CGFloat, moveDir: CGFloat) {
        self.x = x
        self.topY = topY
        self.bottomY = topY + 512 + gap
        self.moveDir = moveDir
        self.topNode = PipePair.makePipe(isTop: true)
        self.bottomNode = PipePair.makePipe(isTop: false)
    }

    static func makePipe(isTop: Bool) -> SKNode {
        let container = SKNode()
        let body = SKShapeNode(rect: CGRect(x: 0, y: 0, width: 64, height: 512))
        body.fillColor = UIColor(red: 105/255, green: 180/255, blue: 42/255, alpha: 1)
        body.strokeColor = .black
        body.lineWidth = 2
        container.addChild(body)

        let capY: CGFloat = isTop ? 0 : (512 - 24)
        let cap = SKShapeNode(rect: CGRect(x: -4, y: capY, width: 72, height: 24))
        cap.fillColor = UIColor(red: 125/255, green: 205/255, blue: 55/255, alpha: 1)
        cap.strokeColor = .black
        cap.lineWidth = 2
        container.addChild(cap)
        return container
    }
}

class CoinItem {
    let node: SKShapeNode
    var x: CGFloat
    let y: CGFloat
    let size: CGFloat = 22
    var collected = false

    init(x: CGFloat, y: CGFloat) {
        self.x = x
        self.y = y
        self.node = SKShapeNode(ellipseOf: CGSize(width: 22, height: 22))
        self.node.fillColor = UIColor(red: 1, green: 215/255, blue: 0, alpha: 1)
        self.node.strokeColor = UIColor(red: 180/255, green: 130/255, blue: 10/255, alpha: 1)
        self.node.lineWidth = 2
    }
}

class GameScene: SKScene {
    let boardWidth: CGFloat = 360
    let boardHeight: CGFloat = 640
    let groundHeight: CGFloat = 80

    var state: GameState = .start
    var isArcadeMode = false

    var musicEnabled = true
    var sfxEnabled = true
    var selectedTrack = 0
    let trackNames = ["Классика", "Киберпанк", "Приключения"]
    let trackNotes: [[Double]] = [,
 ,
        [440, 523, 659, 880, 784, 659, 523, 587]
    ]
    var musicStep = 0
    var lastMusicTime: TimeInterval = 0
    var lastPipeTime: TimeInterval = 0

    var skins: [SkinModel] = [
        SkinModel(id: 0, name: "Классика", price: 0, bodyColor: rgb(248, 200, 34), wingColor: rgb(255, 240, 150), beakColor: rgb(235, 90, 40), unlocked: true),
        SkinModel(id: 1, name: "Кардинал", price: 10, bodyColor: rgb(220, 45, 45), wingColor: rgb(170, 25, 25), beakColor: rgb(255, 180, 30), unlocked: false),
        SkinModel(id: 2, name: "Ниндзя", price: 20, bodyColor: rgb(45, 48, 55), wingColor: rgb(80, 85, 95), beakColor: rgb(235, 90, 40), unlocked: false),
        SkinModel(id: 3, name: "Кибер-бот", price: 30, bodyColor: rgb(45, 145, 235), wingColor: rgb(130, 215, 255), beakColor: rgb(180, 190, 200), unlocked: false),
        SkinModel(id: 4, name: "Король", price: 40, bodyColor: rgb(255, 195, 15), wingColor: rgb(255, 235, 120), beakColor: rgb(235, 90, 40), unlocked: false),
        SkinModel(id: 5, name: "Токсик", price: 50, bodyColor: rgb(90, 235, 40), wingColor: rgb(170, 255, 100), beakColor: rgb(40, 40, 40), unlocked: false),
        SkinModel(id: 6, name: "Призрак", price: 60, bodyColor: rgb(210, 235, 255), wingColor: rgb(240, 250, 255), beakColor: rgb(130, 180, 220), unlocked: false),
        SkinModel(id: 7, name: "Демон", price: 75, bodyColor: rgb(165, 20, 35), wingColor: rgb(110, 10, 20), beakColor: rgb(255, 140, 0), unlocked: false),
        SkinModel(id: 8, name: "Ангел", price: 90, bodyColor: rgb(250, 250, 255), wingColor: rgb(255, 245, 190), beakColor: rgb(255, 200, 60), unlocked: false),
        SkinModel(id: 9, name: "Пират", price: 110, bodyColor: rgb(135, 85, 50), wingColor: rgb(95, 55, 30), beakColor: rgb(235, 160, 40), unlocked: false),
        SkinModel(id: 10, name: "Маг", price: 130, bodyColor: rgb(125, 55, 200), wingColor: rgb(175, 110, 245), beakColor: rgb(255, 210, 50), unlocked: false),
        SkinModel(id: 11, name: "Пингвин", price: 150, bodyColor: rgb(35, 40, 50), wingColor: rgb(235, 240, 245), beakColor: rgb(255, 145, 20), unlocked: false),
        SkinModel(id: 12, name: "Фламинго", price: 175, bodyColor: rgb(255, 115, 175), wingColor: rgb(255, 175, 210), beakColor: rgb(50, 50, 60), unlocked: false),
        SkinModel(id: 13, name: "Изумруд", price: 200, bodyColor: rgb(20, 175, 110), wingColor: rgb(90, 235, 170), beakColor: rgb(255, 215, 40), unlocked: false),
        SkinModel(id: 14, name: "Космонавт", price: 230, bodyColor: rgb(235, 240, 245), wingColor: rgb(255, 120, 30), beakColor: rgb(120, 130, 140), unlocked: false),
        SkinModel(id: 15, name: "Дракон", price: 270, bodyColor: rgb(35, 120, 55), wingColor: rgb(215, 65, 30), beakColor: rgb(255, 80, 20), unlocked: false)
    ]
    var selectedSkin = 0
    var shopIndex = 0

    var levels: [LevelModel] = [
        LevelModel(number: 1, title: "1. Утро", price: 0, unlocked: true, targetPipes: 8, rewardCoins: 5, skyColor: rgb(135, 215, 235), speed: -4, pipeGap: 170, movingPipes: false, coinMultiplier: 1),
        LevelModel(number: 2, title: "2. Полдень", price: 10, unlocked: false, targetPipes: 10, rewardCoins: 8, skyColor: rgb(112, 197, 206), speed: -4, pipeGap: 165, movingPipes: false, coinMultiplier: 1),
        LevelModel(number: 3, title: "3. Закат", price: 20, unlocked: false, targetPipes: 12, rewardCoins: 10, skyColor: rgb(235, 130, 88), speed: -4, pipeGap: 160, movingPipes: true, coinMultiplier: 1),
        LevelModel(number: 4, title: "4. Сумерки", price: 30, unlocked: false, targetPipes: 14, rewardCoins: 12, skyColor: rgb(125, 85, 155), speed: -4, pipeGap: 155, movingPipes: true, coinMultiplier: 1),
        LevelModel(number: 5, title: "5. Ночь (x2)", price: 45, unlocked: false, targetPipes: 15, rewardCoins: 15, skyColor: rgb(22, 32, 64), speed: -5, pipeGap: 155, movingPipes: false, coinMultiplier: 2),
        LevelModel(number: 6, title: "6. Пустыня", price: 60, unlocked: false, targetPipes: 16, rewardCoins: 18, skyColor: rgb(235, 195, 110), speed: -5, pipeGap: 150, movingPipes: false, coinMultiplier: 1),
        LevelModel(number: 7, title: "7. Джунгли", price: 75, unlocked: false, targetPipes: 18, rewardCoins: 20, skyColor: rgb(55, 145, 85), speed: -5, pipeGap: 150, movingPipes: true, coinMultiplier: 1),
        LevelModel(number: 8, title: "8. Океан", price: 95, unlocked: false, targetPipes: 20, rewardCoins: 22, skyColor: rgb(35, 125, 195), speed: -5, pipeGap: 145, movingPipes: true, coinMultiplier: 1),
        LevelModel(number: 9, title: "9. Арктика (x2)", price: 115, unlocked: false, targetPipes: 22, rewardCoins: 25, skyColor: rgb(175, 225, 245), speed: -5, pipeGap: 145, movingPipes: false, coinMultiplier: 2),
        LevelModel(number: 10, title: "10. Вулкан (x2)", price: 140, unlocked: false, targetPipes: 24, rewardCoins: 28, skyColor: rgb(145, 35, 25), speed: -6, pipeGap: 145, movingPipes: true, coinMultiplier: 2),
        LevelModel(number: 11, title: "11. Кибер-сити (x2)", price: 165, unlocked: false, targetPipes: 25, rewardCoins: 32, skyColor: rgb(25, 20, 55), speed: -6, pipeGap: 140, movingPipes: true, coinMultiplier: 2),
        LevelModel(number: 12, title: "12. Космос (x2)", price: 195, unlocked: false, targetPipes: 28, rewardCoins: 35, skyColor: rgb(12, 14, 28), speed: -6, pipeGap: 140, movingPipes: true, coinMultiplier: 2),
        LevelModel(number: 13, title: "13. Марс (x2)", price: 225, unlocked: false, targetPipes: 30, rewardCoins: 40, skyColor: rgb(185, 75, 45), speed: -6, pipeGap: 138, movingPipes: true, coinMultiplier: 2),
        LevelModel(number: 14, title: "14. Матрица (x3)", price: 260, unlocked: false, targetPipes: 32, rewardCoins: 45, skyColor: rgb(10, 35, 15), speed: -7, pipeGap: 138, movingPipes: true, coinMultiplier: 3),
        LevelModel(number: 15, title: "15. Бездна (x3)", price: 300, unlocked: false, targetPipes: 35, rewardCoins: 50, skyColor: rgb(18, 10, 25), speed: -7, pipeGap: 135, movingPipes: true, coinMultiplier: 3),
LevelModel(number: 16, title: "16. Олимп (x3)", price: 350, unlocked: false, targetPipes: 40, rewardCoins: 75, skyColor: rgb(245, 215, 130), speed: -7, pipeGap: 132, movingPipes: true, coinMultiplier: 3)
]
var selectedLevel = 0
var birdX: CGFloat = 45
var birdY: CGFloat = 320
let birdWidth: CGFloat = 34
let birdHeight: CGFloat = 24
var velocityY: CGFloat = 0
let gravity: CGFloat = 1
var pipes: [PipePair] = []
var coins: [CoinItem] = []
var score = 0
var bestArcadeScore = 0
var totalCoins = 0
var hoverTick = 0
let worldLayer = SKNode()
let uiLayer = SKNode()
var birdNode = SKNode()
static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> UIColor {
UIColor(red: r/255, green: g/255, blue: b/255, alpha: a)
}
func skRect(_ x: CGFloat, _ yTop: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
CGRect(x: x, y: boardHeight - yTop - h, width: w, height: h)
}
override func didMove(to view: SKView) {
loadProgress()
addChild(worldLayer)
addChild(uiLayer)
rebuildBird()
rebuildUI()
}
func playSfx(_ freq: Double, _ ms: Int) {
if sfxEnabled { ToneGenerator.shared.play(freq: freq, durationMs: ms, volume: 40) }
}
func rebuildBird() {
birdNode.removeFromParent()
birdNode = makeBirdNode(skin: skins[selectedSkin], scale: 1.0)
birdNode.zPosition = 10
addChild(birdNode)
}
func makeBirdNode(skin: SkinModel, scale: CGFloat) -> SKNode {
let root = SKNode()
root.setScale(scale)
if skin.id == 4 {
let crown = SKShapeNode(rect: CGRect(x: 8, y: 21, width: 16, height: 8))
crown.fillColor = GameScene.rgb(255, 220, 40)
crown.strokeColor = .black
root.addChild(crown)
} else if skin.id == 7 || skin.id == 15 {
let h1 = SKShapeNode(); let p1 = CGMutablePath()
p1.move(to: CGPoint(x: 10, y: 22)); p1.addLine(to: CGPoint(x: 6, y: 33)); p1.addLine(to: CGPoint(x: 15, y: 23)); p1.closeSubpath()
h1.path = p1; h1.fillColor = GameScene.rgb(240, 220, 180); h1.strokeColor = .black
root.addChild(h1)
} else if skin.id == 10 {
let hat = SKShapeNode(); let p = CGMutablePath()
p.move(to: CGPoint(x: 7, y: 22)); p.addLine(to: CGPoint(x: 15, y: 37)); p.addLine(to: CGPoint(x: 25, y: 22)); p.closeSubpath()
hat.path = p; hat.fillColor = GameScene.rgb(75, 25, 135); hat.strokeColor = .black
root.addChild(hat)
}
let body = SKShapeNode(ellipseOf: CGSize(width: birdWidth, height: birdHeight))
body.position = CGPoint(x: birdWidth / 2, y: birdHeight / 2)
body.fillColor = skin.bodyColor
body.strokeColor = .black
body.lineWidth = 2
root.addChild(body)
if skin.id == 2 {
let band = SKShapeNode(rect: CGRect(x: 2, y: 15, width: 29, height: 5))
band.fillColor = GameScene.rgb(210, 30, 30)
band.strokeColor = .clear
root.addChild(band)
}
if skin.id == 3 {
let visor = SKShapeNode(rect: CGRect(x: 18, y: 12, width: 13, height: 8), cornerRadius: 4)
visor.fillColor = GameScene.rgb(0, 255, 240)
visor.strokeColor = .black
root.addChild(visor)
} else {
let eye = SKShapeNode(ellipseOf: CGSize(width: 10, height: 10))
eye.position = CGPoint(x: 24, y: 16)
eye.fillColor = (skin.id == 9) ? .black : .white
eye.strokeColor = .black
root.addChild(eye)
if skin.id != 9 {
let pupil = SKShapeNode(ellipseOf: CGSize(width: 4, height: 4))
pupil.position = CGPoint(x: 26, y: 16)
pupil.fillColor = .black
root.addChild(pupil)
}
}
let beak = SKShapeNode(); let bp = CGMutablePath()
bp.move(to: CGPoint(x: 28, y: 12)); bp.addLine(to: CGPoint(x: 38, y: 8)); bp.addLine(to: CGPoint(x: 28, y: 4)); bp.closeSubpath()
beak.path = bp; beak.fillColor = skin.beakColor; beak.strokeColor = .black
root.addChild(beak)
let wing = SKShapeNode(ellipseOf: CGSize(width: 14, height: 9))
wing.position = CGPoint(x: 13, y: 11)
wing.fillColor = skin.wingColor
wing.strokeColor = .black
root.addChild(wing)
return root
}
func addButton(name: String, rect: CGRect, color: UIColor, text: String, fontSize: CGFloat = 14, textColor: UIColor = .white, border: UIColor? = nil) {
let shape = SKShapeNode(rect: rect, cornerRadius: 12)
shape.fillColor = color
shape.strokeColor = border ?? .clear
shape.lineWidth = border != nil ? 2 : 0
shape.name = name
uiLayer.addChild(shape)
let label = SKLabelNode(fontNamed: "Arial-BoldMT")
label.text = text
label.fontSize = fontSize
label.fontColor = textColor
label.verticalAlignmentMode = .center
label.horizontalAlignmentMode = .center
label.position = CGPoint(x: rect.midX, y: rect.midY)
label.name = name
uiLayer.addChild(label)
}
func rebuildUI() {
uiLayer.removeAllChildren()
uiLayer.zPosition = 50
birdNode.isHidden = (state == .shop || state == .settings)
let topInfo = SKLabelNode(fontNamed: "Arial-BoldMT")
topInfo.text = "Рекорд: (bestArcadeScore)   Монеты: (totalCoins)"
topInfo.fontSize = 15
topInfo.fontColor = .white
topInfo.horizontalAlignmentMode = .left
topInfo.position = CGPoint(x: 14, y: boardHeight - 26)
uiLayer.addChild(topInfo)
if state != .shop && state != .settings {
addButton(name: "house", rect: skRect(12, 36, 56, 44), color: GameScene.rgb(0, 0, 0, 0.55),
text: isArcadeMode ? "АРКАДА" : "УРОВНИ", fontSize: 10, border: GameScene.rgb(130, 235, 110))
addButton(name: "settings", rect: skRect(74, 36, 56, 44), color: GameScene.rgb(0, 0, 0, 0.55),
text: "ОПЦИИ", fontSize: 10, border: GameScene.rgb(255, 210, 60))
}
switch state {
case .start:
let title = SKLabelNode(fontNamed: "Arial-BoldMT")
title.text = isArcadeMode ? "АРКАДНЫЙ МИР" : "МИР УРОВНЕЙ"
title.fontSize = 30
title.fontColor = .white
title.position = CGPoint(x: boardWidth / 2, y: boardHeight - 130)
uiLayer.addChild(title)
let panel = SKShapeNode(rect: skRect(25, 155, boardWidth - 50, 220), cornerRadius: 20)
panel.fillColor = GameScene.rgb(0, 0, 0, 0.55)
panel.strokeColor = .clear
uiLayer.addChild(panel)
if isArcadeMode {
addButton(name: "arcadeInfo", rect: skRect(35, 200, boardWidth - 70, 42),
color: GameScene.rgb(70, 145, 220), text: "Бесконечно • Редкие монеты", fontSize: 13)
} else {
addButton(name: "prevLvl", rect: skRect(35, 200, 36, 42), color: GameScene.rgb(80, 95, 120), text: "<", fontSize: 18)
addButton(name: "nextLvl", rect: skRect(boardWidth - 71, 200, 36, 42), color: GameScene.rgb(80, 95, 120), text: ">", fontSize: 18)
let lvl = levels[selectedLevel]
let label = lvl.unlocked ? "(lvl.title) ((lvl.targetPipes) тр.)" : "(lvl.title) ((lvl.price) мон.)"
let col = lvl.unlocked ? GameScene.rgb(255, 230, 90) : (totalCoins >= lvl.price ? GameScene.rgb(255, 170, 40) : GameScene.rgb(160, 160, 160))
addButton(name: "lvlAction", rect: skRect(75, 200, boardWidth - 150, 42), color: col, text: label, fontSize: 12, textColor: .black)
}
addButton(name: "openShop", rect: skRect(35, 255, boardWidth - 70, 38),
color: GameScene.rgb(255, 195, 25), text: "МАГАЗИН СКИНОВ (16 шт.)", fontSize: 14, textColor: .black)
addButton(name: "startPlay", rect: skRect(55, 310, boardWidth - 110, 44),
color: GameScene.rgb(115, 210, 70), text: "ИГРАТЬ", fontSize: 18, textColor: .black)
case .settings:
let panel = SKShapeNode(rect: skRect(25, 130, boardWidth - 50, 310), cornerRadius: 24)
panel.fillColor = GameScene.rgb(40, 45, 60)
panel.strokeColor = GameScene.rgb(255, 210, 60)
panel.lineWidth = 2
uiLayer.addChild(panel)
addButton(name: "toggleMusic", rect: skRect(45, 195, boardWidth - 90, 44),
color: musicEnabled ? GameScene.rgb(115, 210, 70) : GameScene.rgb(160, 160, 160),
text: "Музыка: (musicEnabled ? "ВКЛ" : "ВЫКЛ")", fontSize: 15, textColor: .black)
addButton(name: "nextTrack", rect: skRect(45, 252, boardWidth - 90, 44),
color: GameScene.rgb(255, 200, 40), text: "Мелодия: (trackNames[selectedTrack])", fontSize: 15, textColor: .black)
addButton(name: "toggleSfx", rect: skRect(45, 309, boardWidth - 90, 44),
color: sfxEnabled ? GameScene.rgb(115, 210, 70) : GameScene.rgb(160, 160, 160),
text: "Звуки: (sfxEnabled ? "ВКЛ" : "ВЫКЛ")", fontSize: 15, textColor: .black)
addButton(name: "closeSub", rect: skRect(85, 375, boardWidth - 170, 40),
color: GameScene.rgb(220, 80, 80), text: "НАЗАД", fontSize: 15)
case .shop:
let panel = SKShapeNode(rect: skRect(25, 125, boardWidth - 50, 355), cornerRadius: 24)
panel.fillColor = GameScene.rgb(40, 45, 60)
panel.strokeColor = GameScene.rgb(255, 210, 60)
panel.lineWidth = 2
uiLayer.addChild(panel)
let s = skins[shopIndex]
let nameLbl = SKLabelNode(fontNamed: "Arial-BoldMT")
nameLbl.text = "(s.name) ((shopIndex + 1)/(skins.count))"
nameLbl.fontSize = 20
nameLbl.fontColor = .white
nameLbl.position = CGPoint(x: boardWidth / 2, y: boardHeight - 200)
uiLayer.addChild(nameLbl)
let preview = makeBirdNode(skin: s, scale: 2.0)
preview.position = CGPoint(x: boardWidth / 2 - 34, y: boardHeight - 295)
uiLayer.addChild(preview)
addButton(name: "prevSkin", rect: skRect(40, 270, 50, 45), color: GameScene.rgb(80, 90, 115), text: "<", fontSize: 22)
addButton(name: "nextSkin", rect: skRect(boardWidth - 90, 270, 50, 45), color: GameScene.rgb(80, 90, 115), text: ">", fontSize: 22)
let actText = (selectedSkin == shopIndex) ? "НАДЕТО" : (s.unlocked ? "ВЫБРАТЬ" : "КУПИТЬ ((s.price))")
let actCol = (selectedSkin == shopIndex) ? GameScene.rgb(100, 180, 255) : (s.unlocked ? GameScene.rgb(115, 210, 70) : GameScene.rgb(255, 200, 40))
addButton(name: "buySkin", rect: skRect(65, 355, boardWidth - 130, 44), color: actCol, text: actText, fontSize: 15, textColor: .black)
addButton(name: "closeSub", rect: skRect(85, 420, boardWidth - 170, 38), color: GameScene.rgb(220, 80, 80), text: "НАЗАД", fontSize: 15)
case .playing:
let sc = SKLabelNode(fontNamed: "Arial-BoldMT")
sc.text = isArcadeMode ? "(score)" : "(score) / (levels[selectedLevel].targetPipes)"
sc.fontSize = 36
sc.fontColor = .white
sc.position = CGPoint(x: boardWidth / 2, y: boardHeight - 95)
uiLayer.addChild(sc)
case .paused:
addButton(name: "resume", rect: skRect(65, 260, boardWidth - 130, 46), color: GameScene.rgb(115, 210, 70), text: "ПРОДОЛЖИТЬ", fontSize: 16, textColor: .black)
addButton(name: "toMenu", rect: skRect(65, 320, boardWidth - 130, 46), color: GameScene.rgb(220, 80, 80), text: "В МЕНЮ", fontSize: 16)
case .victory, .gameOver:
let panel = SKShapeNode(rect: skRect(30, boardHeight / 2 - 95, boardWidth - 60, 190), cornerRadius: 20)
panel.fillColor = GameScene.rgb(0, 0, 0, 0.7)
panel.strokeColor = .clear
uiLayer.addChild(panel)
let title = SKLabelNode(fontNamed: "Arial-BoldMT")
title.text = (state == .victory) ? "ПОБЕДА!" : "GAME OVER"
title.fontSize = 28
title.fontColor = (state == .victory) ? GameScene.rgb(255, 215, 0) : .white
title.position = CGPoint(x: boardWidth / 2, y: boardHeight / 2 + 45)
uiLayer.addChild(title)
let sub = SKLabelNode(fontNamed: "Arial-BoldMT")
sub.text = "Счет: (score)  |  Монеты: (totalCoins)"
sub.fontSize = 17
sub.fontColor = .white
sub.position = CGPoint(x: boardWidth / 2, y: boardHeight / 2 + 10)
uiLayer.addChild(sub)
addButton(name: "restart", rect: skRect(65, boardHeight / 2 + 25, boardWidth - 130, 44),
color: GameScene.rgb(115, 210, 70), text: "ЗАНОВО", fontSize: 16, textColor: .black)
}
}
func startNewRun() {
for p in pipes { p.topNode.removeFromParent(); p.bottomNode.removeFromParent() }
for c in coins { c.node.removeFromParent() }
pipes.removeAll()
coins.removeAll()
score = 0
birdY = boardHeight / 2
velocityY = -9
lastPipeTime = 0
state = .playing
playSfx(520, 60)
rebuildUI()
}
override func touchesBegan(_ touches: Set, with event: UIEvent?) {
guard let touch = touches.first else { return }
let loc = touch.location(in: self)
let hitName = nodes(at: loc).compactMap { $0.name }.first
if let btn = hitName {
switch btn {
case "house":
isArcadeMode.toggle()
for p in pipes { p.topNode.removeFromParent(); p.bottomNode.removeFromParent() }
for c in coins { c.node.removeFromParent() }
pipes.removeAll(); coins.removeAll()
score = 0; velocityY = 0; birdY = boardHeight / 2
state = .start
playSfx(660, 80)
rebuildUI()
return
case "settings":
state = .settings
playSfx(520, 40)
rebuildUI()
return
case "prevLvl":
selectedLevel = (selectedLevel - 1 + levels.count) % levels.count
playSfx(440, 40); rebuildUI(); return
case "nextLvl":
selectedLevel = (selectedLevel + 1) % levels.count
playSfx(440, 40); rebuildUI(); return
case "lvlAction":
if !levels[selectedLevel].unlocked && totalCoins >= levels[selectedLevel].price {
totalCoins -= levels[selectedLevel].price
levels[selectedLevel].unlocked = true
saveProgress(); playSfx(880, 120)
} else {
selectedLevel = (selectedLevel + 1) % levels.count
playSfx(440, 40)
}
rebuildUI(); return
case "openShop":
shopIndex = selectedSkin; state = .shop; playSfx(520, 40); rebuildUI(); return
case "prevSkin":
shopIndex = (shopIndex - 1 + skins.count) % skins.count; playSfx(440, 40); rebuildUI(); return
case "nextSkin":
shopIndex = (shopIndex + 1) % skins.count; playSfx(440, 40); rebuildUI(); return
case "buySkin":
if skins[shopIndex].unlocked {
selectedSkin = shopIndex; saveProgress(); playSfx(620, 60)
} else if totalCoins >= skins[shopIndex].price {
totalCoins -= skins[shopIndex].price
skins[shopIndex].unlocked = true
selectedSkin = shopIndex; saveProgress(); playSfx(880, 120)
} else { playSfx(180, 100) }
rebuildBird(); rebuildUI(); return
case "toggleMusic":
musicEnabled.toggle(); saveProgress(); playSfx(520, 40); rebuildUI(); return
case "nextTrack":
selectedTrack = (selectedTrack + 1) % trackNames.count; musicStep = 0; saveProgress(); playSfx(580, 40); rebuildUI(); return
case "toggleSfx":
sfxEnabled.toggle(); saveProgress(); playSfx(520, 40); rebuildUI(); return
case "closeSub", "toMenu":
state = .start; playSfx(440, 40); rebuildUI(); return
case "resume":
state = .playing; rebuildUI(); return
case "startPlay", "restart":
if isArcadeMode || levels[selectedLevel].unlocked { startNewRun() }
return
default: break
}
}
if state == .playing {
velocityY = -9
playSfx(520, 50)
}
}
func spawnPipes() {
let gap = isArcadeMode ? 155 : levels[selectedLevel].pipeGap
let moving = isArcadeMode ? (score >= 10) : levels[selectedLevel].movingPipes
let minVisible: CGFloat = 65
let maxTopY = boardHeight - groundHeight - gap - minVisible - 512
let minTopY = minVisible - 512
let randomPipeY = CGFloat.random(in: minTopY...maxTopY)
let moveDir: CGFloat = moving ? (Bool.random() ? 1 : -1) : 0
let pair = PipePair(x: boardWidth, topY: randomPipeY, gap: gap, moveDir: moveDir)
worldLayer.addChild(pair.topNode)
worldLayer.addChild(pair.bottomNode)
pipes.append(pair)
let coinChance = isArcadeMode ? 0.35 : 0.80
if Double.random(in: 0...1) < coinChance {
let coin = CoinItem(x: boardWidth + 21, y: randomPipeY + 512 + gap / 2 - 11)
worldLayer.addChild(coin.node)
coins.append(coin)
}
}
override func update(_ currentTime: TimeInterval) {
hoverTick += 1
backgroundColor = isArcadeMode ? GameScene.rgb(112, 197, 206) : levels[selectedLevel].skyColor
if musicEnabled && (state == .playing || state == .settings) && currentTime - lastMusicTime >= 0.26 {
lastMusicTime = currentTime
let notes = trackNotes[selectedTrack]
ToneGenerator.shared.play(freq: notes[musicStep % notes.count], durationMs: 130, volume: 22)
musicStep += 1
}
if state == .start || state == .shop || state == .settings {
birdY = boardHeight / 2 + sin(CGFloat(hoverTick) * 0.12) * 8
birdNode.position = CGPoint(x: birdX, y: boardHeight - birdY - birdHeight)
return
}
guard state == .playing else { return }
if lastPipeTime == 0 { lastPipeTime = currentTime }
if currentTime - lastPipeTime >= 1.5 {
lastPipeTime = currentTime
spawnPipes()
}
let speed: CGFloat = isArcadeMode ? (-4 - min(4, CGFloat(score / 5))) : levels[selectedLevel].speed
let coinReward = isArcadeMode ? 1 : levels[selectedLevel].coinMultiplier
velocityY += gravity
birdY = max(0, birdY + velocityY)
birdNode.position = CGPoint(x: birdX, y: boardHeight - birdY - birdHeight)
let birdRect = CGRect(x: birdX + 2, y: birdY + 2, width: birdWidth - 4, height: birdHeight - 4)
for p in pipes {
let prevRight = p.x + p.width
p.x += speed
if p.moveDir != 0 {
if p.topY + p.height <= 60 { p.moveDir = 1 }
if p.bottomY >= boardHeight - groundHeight - 60 { p.moveDir = -1 }
p.topY += p.moveDir
p.bottomY += p.moveDir
}
p.topNode.position = CGPoint(x: p.x, y: boardHeight - p.topY - p.height)
p.bottomNode.position = CGPoint(x: p.x, y: boardHeight - p.bottomY - p.height)
if prevRight >= birdX && p.x + p.width < birdX && !p.passed {
p.passed = true
score += 1
if isArcadeMode && score > bestArcadeScore {
bestArcadeScore = score
saveProgress()
}
rebuildUI()
if !isArcadeMode && score >= levels[selectedLevel].targetPipes {
totalCoins += levels[selectedLevel].rewardCoins
saveProgress()
state = .victory
playSfx(950, 200)
rebuildUI()
return
}
}
let topRect = CGRect(x: p.x, y: p.topY, width: p.width, height: p.height)
let botRect = CGRect(x: p.x, y: p.bottomY, width: p.width, height: p.height)
if birdRect.intersects(topRect) || birdRect.intersects(botRect) {
state = .gameOver
saveProgress()
playSfx(150, 200)
rebuildUI()
return
}
}
for c in coins {
c.x += speed
c.node.position = CGPoint(x: c.x + 11, y: boardHeight - c.y - 11)
let cRect = CGRect(x: c.x, y: c.y, width: c.size, height: c.size)
if !c.collected && birdRect.intersects(cRect) {
c.collected = true
c.node.removeFromParent()
totalCoins += coinReward
saveProgress()
playSfx(980, 70)
rebuildUI()
}
}
pipes.removeAll {
if $0.x + $0.width < 0 {
$0.topNode.removeFromParent()
$0.bottomNode.removeFromParent()
return true
}
return false
}
coins.removeAll { $0.x + $0.size < 0 || $0.collected }
if birdY + birdHeight >= boardHeight - groundHeight {
birdY = boardHeight - groundHeight - birdHeight
state = .gameOver
saveProgress()
playSfx(150, 200)
rebuildUI()
}
}
func saveProgress() {
let d = UserDefaults.standard
d.set(bestArcadeScore, forKey: "bestArcadeScore")
d.set(totalCoins, forKey: "totalCoins")
d.set(selectedSkin, forKey: "selectedSkin")
d.set(skins.map { $0.unlocked }, forKey: "skinsUnlocked")
d.set(levels.map { $0.unlocked }, forKey: "levelsUnlocked")
d.set(musicEnabled, forKey: "musicEnabled")
d.set(selectedTrack, forKey: "selectedTrack")
d.set(sfxEnabled, forKey: "sfxEnabled")
}
func loadProgress() {
let d = UserDefaults.standard
bestArcadeScore = d.integer(forKey: "bestArcadeScore")
totalCoins = d.integer(forKey: "totalCoins")
selectedSkin = d.integer(forKey: "selectedSkin")
if let sArr = d.array(forKey: "skinsUnlocked") as? [Bool] {
for i in 0..<min(sArr.count, skins.count) { skins[i].unlocked = sArr[i] }
}
if let lArr = d.array(forKey: "levelsUnlocked") as? [Bool] {
for i in 0..<min(lArr.count, levels.count) { levels[i].unlocked = lArr[i] }
}
if d.object(forKey: "musicEnabled") != nil { musicEnabled = d.bool(forKey: "musicEnabled") }
selectedTrack = d.integer(forKey: "selectedTrack") % trackNames.count
if d.object(forKey: "sfxEnabled") != nil { sfxEnabled = d.bool(forKey: "sfxEnabled") }
shopIndex = selectedSkin
}
}
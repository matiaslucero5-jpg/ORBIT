import SwiftUI
import SceneKit
import simd

struct OfflineGlobe: UIViewRepresentable {
    var command: CameraCommand
    var selected: Coordinate
    var reduceMotion: Bool
    var inspect: (Coordinate) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        let coordinator = context.coordinator
        coordinator.install(in: view)
        coordinator.inspect = inspect
        coordinator.move(command, animated: false)
        coordinator.mark(selected)
        view.isAccessibilityElement = true
        view.accessibilityLabel = L10n.text("globe.interactive")
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        let coordinator = context.coordinator
        coordinator.inspect = inspect
        if coordinator.lastCommand != command { coordinator.move(command, animated: !reduceMotion) }
        coordinator.mark(selected)
    }

    static func dismantleUIView(_ view: SCNView, coordinator: Coordinator) {
        view.scene = nil
        coordinator.inspect = nil
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var inspect: ((Coordinate) -> Void)?
        var lastCommand: CameraCommand?
        private let earth = SCNNode()
        private let marker = SCNNode()
        private let camera = SCNNode()
        private weak var view: SCNView?
        private var cameraDistance: Float = 3.7
        private var previousPan = CGPoint.zero
        private var previousScale: CGFloat = 1

        func install(in view: SCNView) {
            self.view = view
            let scene = SCNScene()
            view.scene = scene
            view.backgroundColor = .clear
            view.isOpaque = false
            view.antialiasingMode = .multisampling4X
            view.preferredFramesPerSecond = 60
            view.rendersContinuously = false
            view.allowsCameraControl = false

            earth.geometry = Self.earthMesh()
            scene.rootNode.addChildNode(earth)

            let dot = SCNSphere(radius: 0.014)
            dot.firstMaterial?.diffuse.contents = UIColor(red: 0.28, green: 0.85, blue: 0.91, alpha: 1)
            dot.firstMaterial?.emission.contents = UIColor(red: 0.12, green: 0.37, blue: 0.45, alpha: 1)
            marker.geometry = dot
            earth.addChildNode(marker)

            let cameraObject = SCNCamera()
            cameraObject.fieldOfView = 42
            cameraObject.zNear = 0.05
            cameraObject.zFar = 40
            camera.camera = cameraObject
            camera.position = SCNVector3(0, 0, cameraDistance)
            scene.rootNode.addChildNode(camera)
            view.pointOfView = camera

            let ambient = SCNNode()
            ambient.light = SCNLight()
            ambient.light?.type = .ambient
            ambient.light?.intensity = 800
            ambient.light?.color = UIColor(red: 0.75, green: 0.82, blue: 1, alpha: 1)
            scene.rootNode.addChildNode(ambient)
            let sun = SCNNode()
            sun.light = SCNLight()
            sun.light?.type = .directional
            sun.light?.intensity = 800
            sun.position = SCNVector3(-3, 3, 4)
            sun.look(at: SCNVector3Zero)
            scene.rootNode.addChildNode(sun)

            let pan = UIPanGestureRecognizer(target: self, action: #selector(panned(_:)))
            let pinch = UIPinchGestureRecognizer(target: self, action: #selector(pinched(_:)))
            let tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
            [pan, pinch, tap].forEach { $0.delegate = self; view.addGestureRecognizer($0) }
        }

        private static func vector(_ c: Coordinate) -> SIMD3<Float> {
            let lat = Float(c.latitude * .pi / 180)
            let lon = Float(c.longitude * .pi / 180)
            return SIMD3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon))
        }

        private static func earthMesh() -> SCNGeometry {
            let rows = 90, columns = 180
            var vertices: [SCNVector3] = []
            var normals: [SCNVector3] = []
            var uv: [CGPoint] = []
            var indices: [Int32] = []
            for row in 0...rows {
                for col in 0...columns {
                    let c = Coordinate(latitude: -90 + Double(row) * 180 / Double(rows),
                                       longitude: -180 + Double(col) * 360 / Double(columns))
                    let p = vector(c)
                    let v = SCNVector3(p.x, p.y, p.z)
                    vertices.append(v)
                    normals.append(v)
                    uv.append(CGPoint(x: Double(col) / Double(columns), y: 1 - Double(row) / Double(rows)))
                    if row < rows && col < columns {
                        let a = Int32(row * (columns + 1) + col)
                        let b = a + Int32(columns + 1)
                        indices += [a, a + 1, b, a + 1, b + 1, b]
                    }
                }
            }
            let sources = [SCNGeometrySource(vertices: vertices), SCNGeometrySource(normals: normals),
                           SCNGeometrySource(textureCoordinates: uv)]
            let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
            let geometry = SCNGeometry(sources: sources, elements: [element])
            let material = SCNMaterial()
            material.diffuse.contents = UIImage(named: "EarthMap")
            material.lightingModel = .blinn
            material.specular.contents = UIColor(red: 0.04, green: 0.08, blue: 0.14, alpha: 1)
            material.shininess = 0.25
            geometry.materials = [material]
            return geometry
        }

        func move(_ command: CameraCommand, animated: Bool) {
            lastCommand = command
            if let delta = command.zoomDelta {
                cameraDistance = min(6, max(1.55, cameraDistance * pow(0.86, Float(delta))))
                SCNTransaction.begin()
                SCNTransaction.animationDuration = animated ? 0.4 : 0
                camera.position = SCNVector3(0, 0, cameraDistance)
                SCNTransaction.commit()
                return
            }
            let lat = Float(command.coordinate.latitude * .pi / 180)
            let lon = Float(command.coordinate.longitude * .pi / 180)
            let rotation = simd_quatf(angle: lat, axis: SIMD3(1, 0, 0)) *
                simd_quatf(angle: -lon, axis: SIMD3(0, 1, 0))
            cameraDistance = max(1.55, 3.7 * pow(0.86, Float(command.zoom)))
            SCNTransaction.begin()
            SCNTransaction.animationDuration = animated ? 0.8 : 0
            earth.simdOrientation = rotation
            camera.position = SCNVector3(0, 0, cameraDistance)
            SCNTransaction.commit()
        }

        func mark(_ coordinate: Coordinate) {
            let p = Self.vector(coordinate) * 1.013
            marker.simdPosition = p
        }

        @objc private func panned(_ gesture: UIPanGestureRecognizer) {
            guard let view else { return }
            if gesture.state == .began { previousPan = .zero }
            let point = gesture.translation(in: view)
            let dx = Float(point.x - previousPan.x) * 0.006
            let dy = Float(point.y - previousPan.y) * 0.006
            previousPan = point
            let delta = simd_quatf(angle: dy, axis: SIMD3(1, 0, 0)) *
                simd_quatf(angle: dx, axis: SIMD3(0, 1, 0))
            earth.simdOrientation = delta * earth.simdOrientation
        }

        @objc private func pinched(_ gesture: UIPinchGestureRecognizer) {
            if gesture.state == .began { previousScale = 1 }
            let ratio = Float(gesture.scale / previousScale)
            previousScale = gesture.scale
            guard ratio.isFinite && ratio > 0 else { return }
            cameraDistance = min(6, max(1.55, cameraDistance / ratio))
            camera.position = SCNVector3(0, 0, cameraDistance)
        }

        @objc private func tapped(_ gesture: UITapGestureRecognizer) {
            guard let view,
                  let hit = view.hitTest(gesture.location(in: view), options: nil).first(where: { $0.node === earth })
            else { return }
            let p = hit.localCoordinates
            let lat = atan2(Double(p.y), hypot(Double(p.x), Double(p.z))) * 180 / .pi
            let lon = atan2(Double(p.x), Double(p.z)) * 180 / .pi
            inspect?(Coordinate(latitude: lat, longitude: lon))
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            !(gestureRecognizer is UITapGestureRecognizer) && !(other is UITapGestureRecognizer)
        }
    }
}


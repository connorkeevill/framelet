import AppKit
import FrameletCore
import SwiftUI

struct EditorView: View {
    let capture: Capture
    let copy: ([Mark]) -> Void
    let save: ([Mark]) -> Void

    @StateObject private var session = EditorSession()

    var body: some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) {
                    tools
                    Spacer(minLength: 12)
                    actions
                }
                VStack(alignment: .leading, spacing: 12) {
                    tools
                    actions
                }
            }
            .padding(14)
            .background(.bar)

            Divider()

            GeometryReader { geometry in
                let original = CGSize(width: capture.image.width, height: capture.image.height)
                let scale = min(
                    max(1, geometry.size.width - 40) / original.width,
                    max(1, geometry.size.height - 40) / original.height
                )
                let size = CGSize(width: original.width * scale, height: original.height * scale)
                ZStack {
                    Image(decorative: capture.image, scale: 1)
                        .resizable()
                        .accessibilityLabel("Screenshot")
                    Canvas { context, size in
                        for mark in session.marks + (session.draft.map { [$0] } ?? []) {
                            context.stroke(
                                Path(mark.path(in: size)), with: .color(Color(cgColor: mark.ink.color)),
                                style: StrokeStyle(lineWidth: Mark.lineWidth(in: size), lineCap: .round, lineJoin: .round)
                            )
                        }
                    }
                    .allowsHitTesting(false)
                }
                .frame(width: size.width, height: size.height)
                .background(.white.opacity(0.08))
                .clipShape(.rect)
                .contentShape(.rect)
                .gesture(DragGesture(minimumDistance: 2)
                    .onChanged { value in
                        let point = normalized(value.location, in: size)
                        if session.draft == nil {
                            session.draft = Mark(tool: session.tool, ink: session.ink,
                                                 points: [normalized(value.startLocation, in: size), point])
                        } else if session.draft?.tool == .pen {
                            session.draft?.points.append(point)
                        } else {
                            session.draft?.points[1] = point
                        }
                    }
                    .onEnded { _ in
                        if let draft = session.draft { session.marks.append(draft) }
                        session.draft = nil
                    })
                .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(Color(nsColor: .underPageBackgroundColor))

            Divider()
            HStack {
                Label("Drag on the image to draw", systemImage: "cursorarrow.motionlines")
                Spacer()
                Text("\(capture.image.width) × \(capture.image.height) px")
                    .monospacedDigit()
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .frame(minWidth: 479, minHeight: 360)
    }

    private var tools: some View {
        HStack(spacing: 12) {
            Picker("Tool", selection: $session.tool) {
                ForEach(MarkTool.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()

            Picker("Ink", selection: $session.ink) {
                ForEach(Ink.allCases) { Text($0.rawValue).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
        }
    }

    private var actions: some View {
        HStack(spacing: 8) {
            Button("Undo", systemImage: "arrow.uturn.backward") { _ = session.marks.popLast() }
                .labelStyle(.iconOnly)
                .keyboardShortcut("z")
                .disabled(session.marks.isEmpty)
                .help("Undo last mark")
            Button("Copy") { copy(session.marks) }
                .keyboardShortcut("c")
            Button("Save PNG…") { save(session.marks) }
                .keyboardShortcut("s")
                .buttonStyle(.borderedProminent)
        }
    }

    private func normalized(_ point: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(x: min(1, max(0, point.x / size.width)), y: min(1, max(0, point.y / size.height)))
    }
}

private final class EditorSession: ObservableObject {
    @Published var tool = MarkTool.arrow
    @Published var ink = Ink.coral
    @Published var marks: [Mark] = []
    @Published var draft: Mark?
}

struct PreviewView: View {
    let capture: Capture
    let copy: () -> Void
    let edit: () -> Void
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Screenshot captured", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .symbolRenderingMode(.hierarchical)
                Spacer()
                Button("Dismiss preview", systemImage: "xmark") { dismiss() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
            }
            Image(decorative: capture.image, scale: 1)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.black.opacity(0.15), in: .rect(cornerRadius: 7))
                .accessibilityLabel("Screenshot preview")
            HStack(spacing: 8) {
                Text("\(capture.image.width) × \(capture.image.height)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Copy", action: copy)
                Button("Annotate", action: edit)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(14)
        .frame(width: 314, height: 228)
        .background(.regularMaterial, in: .rect(cornerRadius: 14))
    }
}

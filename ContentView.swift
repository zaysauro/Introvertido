import SwiftUI
import PhotosUI
import AVKit
import UniformTypeIdentifiers
import UIKit
import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import UserNotifications

// MARK: - Helpers and Models

/// Enum representing the type of media contained in a post.
enum MediaType: String, Codable {
    case text
    case image
    case audio
    case video
}

/// Represents a single image stored in an album.  Each image has an identifier, the raw data, and an optional caption.
struct AlbumImage: Identifiable, Codable, Equatable {
    let id: UUID
    var data: Data
    var caption: String?

    init(id: UUID = UUID(), data: Data, caption: String? = nil) {
        self.id = id
        self.data = data
        self.caption = caption
    }
}

/// Represents a photo album belonging to a user.  Each album stores a title and an array of images.
struct Album: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var images: [AlbumImage]

    init(id: UUID = UUID(), title: String, images: [AlbumImage] = []) {
        self.id = id
        self.title = title
        self.images = images
    }
}

/// Represents a comment on a post.  Each comment stores the author, text, timestamp, likes and replies.
struct PostComment: Identifiable, Codable, Equatable {
    let id: UUID
    let authorID: UUID
    var text: String
    var date: Date
    var likedBy: [UUID] = []
    var replies: [PostComment] = []

    init(id: UUID = UUID(), authorID: UUID, text: String, date: Date = Date(), likedBy: [UUID] = [], replies: [PostComment] = []) {
        self.id = id
        self.authorID = authorID
        self.text = text
        self.date = date
        self.likedBy = likedBy
        self.replies = replies
    }
}

/// Represents a single post in the feed.  A post may contain text, an image, an audio recording or a video.  Posts
/// track who created them, when they were created, the mood of the author at creation time, and store likes and comments.
struct Post: Identifiable, Codable, Equatable {
    let id: UUID
    let authorID: UUID
    var type: MediaType
    var text: String?
    var imageData: Data?
    var audioURL: URL?
    var videoURL: URL?
    var mood: String?
    var date: Date
    var albumID: UUID?
    var likedBy: [UUID] = []
    var comments: [PostComment] = []

    init(id: UUID = UUID(), authorID: UUID, type: MediaType, text: String? = nil, imageData: Data? = nil, audioURL: URL? = nil, videoURL: URL? = nil, mood: String? = nil, date: Date = Date(), albumID: UUID? = nil, likedBy: [UUID] = [], comments: [PostComment] = []) {
        self.id = id
        self.authorID = authorID
        self.type = type
        self.text = text
        self.imageData = imageData
        self.audioURL = audioURL
        self.videoURL = videoURL
        self.mood = mood
        self.date = date
        self.albumID = albumID
        self.likedBy = likedBy
        self.comments = comments
    }
}

/// Represents a single chat message.  Chat messages may optionally reply to another message.
struct ChatMessage: Identifiable, Codable, Equatable {
    let id: UUID
    let senderID: UUID
    var text: String
    var date: Date
    var replyToMessageID: UUID?
    var imageData: Data? = nil
    var audioURL: URL? = nil
    var videoURL: URL? = nil

    init(id: UUID = UUID(), senderID: UUID, text: String,
         date: Date = Date(), replyToMessageID: UUID? = nil,
         imageData: Data? = nil, audioURL: URL? = nil, videoURL: URL? = nil) {
        self.id = id
        self.senderID = senderID
        self.text = text
        self.date = date
        self.replyToMessageID = replyToMessageID
        self.imageData = imageData
        self.audioURL = audioURL
        self.videoURL = videoURL
    }
}

/// Represents an event in the shared agenda.  Each event stores a title, date, optional description, who created it
/// and any comments on the event.  We reuse ChatMessage as the type for comments to leverage existing structures.
struct AgendaEvent: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var date: Date
    var description: String?
    var createdBy: UUID
    var comments: [ChatMessage]

    init(id: UUID = UUID(), title: String, date: Date, description: String? = nil, createdBy: UUID, comments: [ChatMessage] = []) {
        self.id = id
        self.title = title
        self.date = date
        self.description = description
        self.createdBy = createdBy
        self.comments = comments
    }
}

/// Represents a user of the social network.  Users store a variety of preferences and assets including
/// profile image, header image, mood, Apple Music details, albums and friends.
struct User: Identifiable, Codable, Equatable {
    let id: UUID
    var username: String
    var mood: String
    var profileColorHex: String
    var profileImageData: Data?
    var headerImageData: Data?
    var birthday: Date?
    var albums: [Album]
    var friends: [UUID]
    var appleMusicURL: String?
    var appleMusicPlaylistURL: String?

    init(id: UUID = UUID(), username: String, mood: String = "😐", profileColorHex: String = "#4472c4", profileImageData: Data? = nil, headerImageData: Data? = nil, birthday: Date? = nil, albums: [Album] = [], friends: [UUID] = [], appleMusicURL: String? = nil, appleMusicPlaylistURL: String? = nil) {
        self.id = id
        self.username = username
        self.mood = mood
        self.profileColorHex = profileColorHex
        self.profileImageData = profileImageData
        self.headerImageData = headerImageData
        self.birthday = birthday
        self.albums = albums
        self.friends = friends
        self.appleMusicURL = appleMusicURL
        self.appleMusicPlaylistURL = appleMusicPlaylistURL
    }

    /// Computed property producing an invitation code derived from the user's UUID.  The invite code is the first 8
    /// characters of the user's UUID string with hyphens removed.
    var inviteCode: String {
        let raw = id.uuidString.replacingOccurrences(of: "-", with: "")
        return String(raw.prefix(8)).uppercased()
    }
}

// MARK: - Color Extension

extension Color {
    /// Initializes a Color from a hex string like "#RRGGBB" or "#RRGGBBAA".
    init?(hex: String) {
        var hexString = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if hexString.hasPrefix("#") { hexString.removeFirst() }
        var r: UInt64 = 0, g: UInt64 = 0, b: UInt64 = 0, a: UInt64 = 255
        let len = hexString.count
        guard len == 6 || len == 8 else { return nil }
        var value: UInt64 = 0
        guard Scanner(string: hexString).scanHexInt64(&value) else { return nil }
        if len == 6 {
            r = (value & 0xFF0000) >> 16
            g = (value & 0x00FF00) >> 8
            b = (value & 0x0000FF)
        } else {
            r = (value & 0xFF000000) >> 24
            g = (value & 0x00FF0000) >> 16
            b = (value & 0x0000FF00) >> 8
            a = (value & 0x000000FF)
        }
        self = Color(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: Double(a) / 255.0
        )
    }

    /// Converts a Color into a hex string representation including alpha (#RRGGBBAA).
    var toHex: String? {
        guard let components = UIColor(self).cgColor.components else { return nil }
        var r = components[0]
        var g = components.count >= 3 ? components[1] : components[0]
        var b = components.count >= 3 ? components[2] : components[0]
        var a = components.count >= 4 ? components[3] : 1.0
        if components.count == 2 {
            r = components[0]; g = components[0]; b = components[0]; a = components[1]
        }
        let ri = Int(r * 255)
        let gi = Int(g * 255)
        let bi = Int(b * 255)
        let ai = Int(a * 255)
        return String(format: "#%02X%02X%02X%02X", ri, gi, bi, ai)
    }
}

// MARK: - Haptics Helper

enum HapticsHelper {
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func error() { UINotificationFeedbackGenerator().notificationOccurred(.error) }
    static func impact() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
}

// MARK: - QR Helper

struct QRHelper {
    /// Generates a UIImage QR code from the input string.
    static func makeQRCode(from string: String) -> UIImage? {
        let data = Data(string.utf8)
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        filter.setValue(data, forKey: "inputMessage")
        filter.correctionLevel = "M"
        guard let outputImage = filter.outputImage else { return nil }
        let scaled = outputImage.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        if let cgimg = context.createCGImage(scaled, from: scaled.extent) {
            return UIImage(cgImage: cgimg)
        }
        return nil
    }
}

// MARK: - Notification Scheduling

/// Schedules a local notification on the user's birthday.  This helper requests notification
/// permissions if not already granted and schedules a yearly recurring notification at 9am.
func scheduleBirthdayNotification(for user: User) {
    guard let birthday = user.birthday else { return }
    let center = UNUserNotificationCenter.current()
    // Request authorization
    center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
        guard granted && error == nil else { return }
        // Remove existing notifications for this user
        center.removePendingNotificationRequests(withIdentifiers: ["birthday_\(user.id.uuidString)"])
        // Schedule
        var dateComponents = Calendar.current.dateComponents([.month, .day], from: birthday)
        dateComponents.hour = 9
        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let content = UNMutableNotificationContent()
        content.title = "🎉 Feliz Aniversário!"
        content.body = "Hoje é o aniversário de \(user.username)!"
        content.sound = .default
        let request = UNNotificationRequest(identifier: "birthday_\(user.id.uuidString)", content: content, trigger: trigger)
        center.add(request, withCompletionHandler: nil)
    }
}

// MARK: - UI Styles

/// Contains theme colors used throughout the app.  The accent color is derived from the user's hex string.
struct Theme {
    static func accent(from hex: String) -> Color {
        Color(hex: hex) ?? Color.blue
    }
    static var bg: Color { Color(UIColor.systemBackground) }
    static var groupedBG: Color { Color(UIColor.systemGroupedBackground) }
    static var card: Color { Color(UIColor.secondarySystemBackground) }
}

/// Capsule button style used across the app.  Can be filled or outlined depending on the 'filled' flag.
struct CapsuleButtonStyle: ButtonStyle {
    var accent: Color
    var filled: Bool = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
            .background(
                Group {
                    if filled {
                        accent.opacity(configuration.isPressed ? 0.8 : 1.0)
                    } else {
                        Color.clear
                    }
                }
            )
            .overlay(
                Capsule().stroke(accent.opacity(0.35), lineWidth: 1)
            )
            .foregroundColor(filled ? Color.white : accent)
            .clipShape(Capsule())
            .animation(.easeInOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Modifier giving surfaces a card-like appearance.  Cards have a subtle shadow and border.
struct CardStyle: ViewModifier {
    var stroke: Color
    func body(content: Content) -> some View {
        content
            .padding(12)
            .background(Theme.card)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(stroke.opacity(0.35), lineWidth: 1)
            )
            .cornerRadius(14)
            .shadow(color: Color.black.opacity(0.05), radius: 6, x: 0, y: 3)
    }
}

extension View {
    func cardStyle(stroke: Color) -> some View { self.modifier(CardStyle(stroke: stroke)) }
}

/// TextField style used in chat and posts.  Presents a capsule-shaped border with padding.
struct CapsuleTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<_Label>) -> some View {
        configuration
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .background(Theme.card)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.08), lineWidth: 1))
            .cornerRadius(12)
    }
}

// MARK: - Reusable Views
// MARK: - Keyboard Dismiss Helper
extension View {
    /// Oculta o teclado quando o usuário toca fora dos campos.
    func hideKeyboardOnTap() -> some View {
        self.onTapGesture {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        }
    }
}
/// A lightweight toast view used to display transient notifications at the top of the screen.  The
/// toast text is styled with a subtle background and rounded corners so that it stands out against
/// the app's content without being overly intrusive.  This view is not shown directly—see
/// `ContentView` for an example of how it can be layered over other views.
struct ToastView: View {
    /// The text to display in the toast.
    let text: String
    var body: some View {
        Text(text)
            .font(.callout.weight(.semibold))
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.black.opacity(0.1), lineWidth: 1)
            )
            .cornerRadius(12)
            .shadow(color: Color.black.opacity(0.15), radius: 8, x: 0, y: 6)
    }
}

/// Displays a small statistic with a title.  Used in the profile header to show counts of posts,
/// albums and friends.  The accent color highlights the value to draw the eye while the title is
/// rendered in a secondary colour.
struct MetricView: View {
    let title: String
    let value: Int
    let accent: Color
    var body: some View {
        VStack(spacing: 4) {
            Text("\(value)")
                .font(.title3.weight(.bold))
                .foregroundColor(accent)
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .hideKeyboardOnTap()
        .frame(maxWidth: .infinity)
        .padding(8)
        .background(Theme.card)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(accent.opacity(0.25), lineWidth: 1)
        )
        .cornerRadius(12)
    }
}

/// A compact card linking to an Apple Music song or playlist.  Tapping the play icon opens the
/// provided URL in Apple Music.  The card shows an icon, a title and a subtitle identifying the
/// content as Apple Music.
struct MiniMusicCard: View {
    let title: String
    let urlString: String
    let accent: Color
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "music.note")
                .font(.title2)
                .foregroundColor(accent)
                .frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text("Apple Music")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            Spacer()
            if let url = URL(string: urlString) {
                Link(destination: url) {
                    Image(systemName: "play.circle.fill")
                        .font(.title2)
                        .foregroundColor(accent)
                }
            }
        }
        .padding(8)
        .background(Theme.card)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(accent.opacity(0.25), lineWidth: 1)
        )
        .cornerRadius(12)
    }
}

/// Represents a single album row in the profile screen.  Shows a preview image (if available),
/// album title and the number of photos.  Tapping the row navigates to the album detail view.
struct AlbumRow: View {
    let album: Album
    let accent: Color
    var body: some View {
        HStack(spacing: 12) {
            if let first = album.images.first, let img = UIImage(data: first.data) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 60, height: 60)
                    .clipped()
                    .cornerRadius(8)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(accent.opacity(0.15))
                        .frame(width: 60, height: 60)
                    Image(systemName: "photo")
                        .font(.title2)
                        .foregroundColor(accent)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(album.title)
                    .font(.subheadline.weight(.semibold))
                Text("\(album.images.count) fotos")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundColor(.secondary)
        }
        .padding(8)
        .background(Theme.card)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(accent.opacity(0.25), lineWidth: 1)
        )
        .cornerRadius(12)
    }
}
struct ZoomableImageView: View {
    let image: UIImage
    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1.0
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScrollView([.horizontal, .vertical], showsIndicators: false) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(scale)
                    .gesture(MagnificationGesture().onChanged { value in
                        scale = value.magnitude
                    })
                    .padding()
            }
            VStack {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title)
                            .foregroundColor(.white.opacity(0.9))
                    }
                    Spacer()
                }
                .padding()
                Spacer()
            }
        }
    }
}
/// Displays a chat bubble for a single message.  The bubble is left or right aligned depending on
/// whether the message was sent by the current user.  If a reply preview is supplied it is shown
/// above the message text.  Optionally displays the sender's avatar.
struct ChatBubble: View {
    var isMe: Bool
    var accent: Color
    var text: String
    var profileImageData: Data?
    var replyPreview: String?
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if !isMe {
                if let data = profileImageData, let img = UIImage(data: data) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 32, height: 32)
                        .clipShape(Circle())
                } else {
                    Circle()
                        .fill(accent.opacity(0.15))
                        .frame(width: 32, height: 32)
                }
            }
            VStack(alignment: isMe ? .trailing : .leading, spacing: 4) {
                if let reply = replyPreview {
                    Text(reply)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .padding(4)
                        .background(Color.black.opacity(0.05))
                        .cornerRadius(6)
                }
                Text(text)
                    .padding(10)
                    .background(isMe ? accent.opacity(0.15) : Theme.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke((isMe ? accent : Color.black.opacity(0.1)).opacity(0.35), lineWidth: 1)
                    )
                    .cornerRadius(14)
            }
            if isMe {
                if let data = profileImageData, let img = UIImage(data: data) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 32, height: 32)
                        .clipShape(Circle())
                } else {
                    Circle()
                        .fill(accent.opacity(0.15))
                        .frame(width: 32, height: 32)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

/// Shows the images in an album as a grid and allows adding new images.  Users can edit captions
/// and delete images.  When a new image is saved a corresponding post is created for the album.
struct AlbumDetailView: View {
    @Binding var album: Album
    @Binding var currentUser: User?
    @Binding var posts: [Post]
    @State private var selectedItems: [PhotosPickerItem] = []
    @State private var newImageData: Data?
    @State private var newCaption: String = ""
    @State private var isEditing: Bool = false
    @State private var editingImage: AlbumImage? = nil
    @State private var showEditCaptionSheet: Bool = false
    var body: some View {
        VStack {
            HStack {
                Button(isEditing ? "Concluir" : "Editar") {
                    isEditing.toggle()
                }
                Spacer()
            }
            .padding([.horizontal, .top])
            ScrollView {
                let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 3)
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(album.images) { img in
                        if let uiImage = UIImage(data: img.data) {
                            ZStack(alignment: .topTrailing) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(maxWidth: .infinity)
                                    .frame(height: UIScreen.main.bounds.width / 3)
                                    .clipped()
                                    .contextMenu {
                                        Button("Editar legenda") {
                                            editingImage = img
                                            newCaption = img.caption ?? ""
                                            showEditCaptionSheet = true
                                        }
                                        Button("Excluir", role: .destructive) {
                                            if let index = album.images.firstIndex(where: { $0.id == img.id }) {
                                                album.images.remove(at: index)
                                            }
                                        }
                                    }
                                if isEditing {
                                    Button(action: {
                                        if let index = album.images.firstIndex(where: { $0.id == img.id }) {
                                            album.images.remove(at: index)
                                        }
                                    }) {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundColor(.red)
                                            .padding(6)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(4)
            }
            Divider()
            VStack {
                PhotosPicker(selection: $selectedItems, matching: .any(of: [.images, .videos]), photoLibrary: .shared()) {
                    Text("Adicionar Itens (múltiplos)")
                        .padding(8)
                        .background(Color.blue.opacity(0.2))
                        .cornerRadius(8)
                }
                .onChange(of: selectedItems) { items in
                    Task {
                        for item in items {
                            if let data = try? await item.loadTransferable(type: Data.self) {
                                let newImg = AlbumImage(data: data, caption: nil)
                                album.images.append(newImg)
                                if let user = currentUser {
                                    let newPost = Post(authorID: user.id, type: .image,
                                                       text: nil, imageData: data,
                                                       mood: user.mood, date: Date(),
                                                       albumID: album.id)
                                    posts.insert(newPost, at: 0)
                                }
                            }
                        }
                        selectedItems = []
                        HapticsHelper.success()
                    }
                }
                TextField("Legenda (opcional)", text: $newCaption)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                Button("Salvar") {
                    if let data = newImageData {
                        let newImg = AlbumImage(data: data, caption: newCaption.isEmpty ? nil : newCaption)
                        album.images.append(newImg)
                        if let user = currentUser {
                            let newPost = Post(authorID: user.id, type: .image, text: nil, imageData: data, mood: user.mood, date: Date(), albumID: album.id)
                            posts.insert(newPost, at: 0)
                        }
                        HapticsHelper.success()
                        newImageData = nil
                        newCaption = ""
                        // selectedImage = nil // Commented out or remove if not defined
                    }
                }
                .padding(.top)
            }
            .padding()
        }
        .navigationTitle(album.title)
        .sheet(isPresented: $showEditCaptionSheet) {
            NavigationView {
                Form {
                    Section(header: Text("Legenda")) {
                        TextField("Legenda", text: $newCaption)
                    }
                }
                .navigationTitle("Editar legenda")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Salvar") {
                            if let editing = editingImage,
                               let idx = album.images.firstIndex(where: { $0.id == editing.id }) {
                                album.images[idx] = AlbumImage(id: editing.id,
                                                               data: editing.data,
                                                               caption: newCaption.isEmpty ? nil : newCaption)
                            }
                            showEditCaptionSheet = false
                        }
                    }
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancelar") { showEditCaptionSheet = false }
                    }
                }
            }
        }
    } // closes VStack
} // closes body and struct AlbumDetailView
    
    // MARK: - Image & Video Pickers
    
    /// Presents the camera to capture a photo and returns the resulting image via a closure.
    struct ImageCameraPicker: UIViewControllerRepresentable {
        var onImage: (UIImage?) -> Void
        func makeCoordinator() -> Coordinator { Coordinator(onImage: onImage) }
        func makeUIViewController(context: Context) -> UIImagePickerController {
            let picker = UIImagePickerController()
            picker.sourceType = .camera
            picker.mediaTypes = ["public.image"]
            picker.delegate = context.coordinator
            return picker
        }
        func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
        class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
            let onImage: (UIImage?) -> Void
            init(onImage: @escaping (UIImage?) -> Void) { self.onImage = onImage }
            func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
                let image = info[.originalImage] as? UIImage
                onImage(image)
                picker.dismiss(animated: true)
            }
            func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
                onImage(nil)
                picker.dismiss(animated: true)
            }
        }
    }
    
    /// Presents the camera to record a video and returns the resulting URL via a closure.
    struct VideoCameraPicker: UIViewControllerRepresentable {
        var onVideo: (URL?) -> Void
        func makeCoordinator() -> Coordinator { Coordinator(onVideo: onVideo) }
        func makeUIViewController(context: Context) -> UIImagePickerController {
            let picker = UIImagePickerController()
            picker.sourceType = .camera
            picker.mediaTypes = ["public.movie"]
            picker.videoQuality = .typeMedium
            picker.delegate = context.coordinator
            return picker
        }
        func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
        class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
            let onVideo: (URL?) -> Void
            init(onVideo: @escaping (URL?) -> Void) { self.onVideo = onVideo }
            func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
                let url = info[.mediaURL] as? URL
                onVideo(url)
                picker.dismiss(animated: true)
            }
            func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
                onVideo(nil)
                picker.dismiss(animated: true)
            }
        }
    }
    
    /// Presents the photo library to choose an image and returns the selected image.
    struct ImageLibraryPicker: UIViewControllerRepresentable {
        var onImage: (UIImage?) -> Void
        func makeCoordinator() -> Coordinator { Coordinator(onImage: onImage) }
        func makeUIViewController(context: Context) -> UIImagePickerController {
            let picker = UIImagePickerController()
            picker.sourceType = .photoLibrary
            picker.mediaTypes = ["public.image"]
            picker.delegate = context.coordinator
            return picker
        }
        func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
        class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
            let onImage: (UIImage?) -> Void
            init(onImage: @escaping (UIImage?) -> Void) { self.onImage = onImage }
            func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
                let image = info[.originalImage] as? UIImage
                onImage(image)
                picker.dismiss(animated: true)
            }
            func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
                onImage(nil)
                picker.dismiss(animated: true)
            }
        }
    }
    
    /// Presents the photo library to choose a video and returns the selected URL.
    struct VideoLibraryPicker: UIViewControllerRepresentable {
        var onVideo: (URL?) -> Void
        func makeCoordinator() -> Coordinator { Coordinator(onVideo: onVideo) }
        func makeUIViewController(context: Context) -> UIImagePickerController {
            let picker = UIImagePickerController()
            picker.sourceType = .photoLibrary
            picker.mediaTypes = ["public.movie"]
            picker.videoQuality = .typeMedium
            picker.delegate = context.coordinator
            return picker
        }
        func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
        class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
            let onVideo: (URL?) -> Void
            init(onVideo: @escaping (URL?) -> Void) { self.onVideo = onVideo }
            func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
                let url = info[.mediaURL] as? URL
                onVideo(url)
                picker.dismiss(animated: true)
            }
            func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
                onVideo(nil)
                picker.dismiss(animated: true)
            }
        }
    }
    
    /// Presents a document picker to select an audio file and returns its URL.
    struct AudioDocumentPicker: UIViewControllerRepresentable {
        var onAudio: (URL?) -> Void
        func makeCoordinator() -> Coordinator { Coordinator(onAudio: onAudio) }
        func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
            let picker = UIDocumentPickerViewController(forOpeningContentTypes: [UTType.audio], asCopy: true)
            picker.allowsMultipleSelection = false
            picker.delegate = context.coordinator
            return picker
        }
        func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}
        class Coordinator: NSObject, UIDocumentPickerDelegate {
            let onAudio: (URL?) -> Void
            init(onAudio: @escaping (URL?) -> Void) { self.onAudio = onAudio }
            func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
                onAudio(urls.first)
            }
            func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
                onAudio(nil)
            }
        }
    }
    /// Presents a QR code scanner.  The scanner will call `onCode` when a code is read.
    struct QRScannerView: UIViewControllerRepresentable {
        var onCode: (String) -> Void
        func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }
        func makeUIViewController(context: Context) -> UIViewController {
            let controller = ScannerController()
            controller.onCode = onCode
            controller.delegate = context.coordinator
            return controller
        }
        func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
        class Coordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate {
            let onCode: (String) -> Void
            init(onCode: @escaping (String) -> Void) { self.onCode = onCode }
            func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
                guard let obj = metadataObjects.first as? AVMetadataMachineReadableCodeObject, let str = obj.stringValue else { return }
                onCode(str)
            }
        }
        class ScannerController: UIViewController {
            var onCode: ((String) -> Void)?
            var delegate: (any AVCaptureMetadataOutputObjectsDelegate)?
            private let session = AVCaptureSession()
            override func viewDidLoad() {
                super.viewDidLoad()
                view.backgroundColor = .black
                guard let device = AVCaptureDevice.default(for: .video), let input = try? AVCaptureDeviceInput(device: device) else { return }
                if session.canAddInput(input) { session.addInput(input) }
                let output = AVCaptureMetadataOutput()
                if session.canAddOutput(output) { session.addOutput(output) }
                output.setMetadataObjectsDelegate(delegate, queue: DispatchQueue.main)
                output.metadataObjectTypes = [.qr]
                let preview = AVCaptureVideoPreviewLayer(session: session)
                preview.videoGravity = .resizeAspectFill
                preview.frame = view.bounds
                view.layer.addSublayer(preview)
            }
            override func viewDidAppear(_ animated: Bool) {
                super.viewDidAppear(animated)
                if !session.isRunning { session.startRunning() }
            }
            override func viewWillDisappear(_ animated: Bool) {
                super.viewWillDisappear(animated)
                if session.isRunning { session.stopRunning() }
            }
        }
    }
    // MARK: - UserDefaults Helpers
    
    extension UserDefaults {
        private enum Keys {
            static let currentUser = "currentUser"
            static let allUsers = "allUsers"
            static let posts = "groupPosts"
            static let chat = "chatMessages"
            static let events = "agendaEvents"
        }
        
        func saveCurrentUser(_ user: User?) {
            guard let user = user else {
                removeObject(forKey: Keys.currentUser)
                return
            }
            if let encoded = try? JSONEncoder().encode(user) {
                set(encoded, forKey: Keys.currentUser)
            }
        }
        func loadCurrentUser() -> User? {
            if let data = data(forKey: Keys.currentUser), let user = try? JSONDecoder().decode(User.self, from: data) {
                return user
            }
            return nil
        }
        func saveUsers(_ users: [User]) {
            if let encoded = try? JSONEncoder().encode(users) { set(encoded, forKey: Keys.allUsers) }
        }
        func loadUsers() -> [User] {
            if let data = data(forKey: Keys.allUsers), let arr = try? JSONDecoder().decode([User].self, from: data) {
                return arr
            }
            return []
        }
        func savePosts(_ posts: [Post]) {
            if let encoded = try? JSONEncoder().encode(posts) { set(encoded, forKey: Keys.posts) }
        }
        func loadPosts() -> [Post] {
            if let data = data(forKey: Keys.posts), let arr = try? JSONDecoder().decode([Post].self, from: data) { return arr }
            return []
        }
        func saveChat(_ msgs: [ChatMessage]) {
            if let encoded = try? JSONEncoder().encode(msgs) { set(encoded, forKey: Keys.chat) }
        }
        func loadChat() -> [ChatMessage] {
            if let data = data(forKey: Keys.chat), let arr = try? JSONDecoder().decode([ChatMessage].self, from: data) { return arr }
            return []
        }
        func saveEvents(_ events: [AgendaEvent]) {
            if let encoded = try? JSONEncoder().encode(events) { set(encoded, forKey: Keys.events) }
        }
        func loadEvents() -> [AgendaEvent] {
            if let data = data(forKey: Keys.events), let arr = try? JSONDecoder().decode([AgendaEvent].self, from: data) { return arr }
            return []
        }
    }
    
    // MARK: - Content View
    
    /// The root view of the application.  Handles user onboarding, tab navigation and persistence.
    struct ContentView: View {
        // Persistence keys
        @AppStorage("currentUser") private var currentUserData: Data = Data()
        @AppStorage("allUsers") private var allUsersData: Data = Data()
        @AppStorage("posts") private var postsData: Data = Data()
        @AppStorage("chatMessages") private var chatData: Data = Data()
        @AppStorage("agendaEvents") private var eventsData: Data = Data()
        
        // In-memory state
        @State private var currentUser: User? = nil
        @State private var users: [User] = []
        @State private var posts: [Post] = []
        @State private var chatMessages: [ChatMessage] = []
        @State private var events: [AgendaEvent] = []
        // Removed variables not present in original code
        // Sign up
        @State private var signupName: String = ""
        // Toast
        @State private var toastText: String? = nil
        
        var body: some View {
            VStack {
                if let user = currentUser {
                    TabView {
                        GroupFeedView(currentUser: user, posts: $posts, users: $users, chatMessages: $chatMessages)
                            .tabItem { Label("Feed", systemImage: "person.2.fill") }
                        UserProfileView(currentUser: $currentUser, users: $users, posts: $posts)
                            .tabItem { Label("Perfil", systemImage: "person.crop.circle") }
                        ChatView(currentUser: user, chatMessages: $chatMessages, users: $users)
                            .tabItem { Label("Chat", systemImage: "message") }
                        AgendaView(currentUser: user, users: $users, events: $events, posts: $posts)
                            .tabItem { Label("Agenda", systemImage: "calendar") }
                        SettingsView(currentUser: $currentUser, users: $users, toastText: $toastText, isSharingQR: .constant(false), qrImageToShare: .constant(nil))
                            .tabItem { Label("Config", systemImage: "gearshape") }
                    }
                } else {
                    // Sign up screen
                    VStack {
                        Text("Bem‑vindo!").font(.largeTitle).padding(.bottom, 4)
                        Text("Digite seu nome de usuário").padding(.bottom, 8)
                        TextField("Nome", text: $signupName)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.words)
                            .padding()
                        Button(action: createAccount) {
                            Text("Criar conta")
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.blue)
                                .foregroundColor(.white)
                                .cornerRadius(8)
                        }
                        .hideKeyboardOnTap()
                        .disabled(signupName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .opacity(signupName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.6 : 1)
                        Text("Mínimo de 2 caracteres").font(.caption).foregroundColor(.secondary)
                        Spacer()
                    }
                    .padding()
                    .onAppear { loadData() }
                }
            }
            .onAppear { loadData() }
            .overlay(alignment: .top) {
                if let text = toastText {
                    ToastView(text: text).padding(.top, 12)
                }
            }
        }
        
        private func createAccount() {
            let name = signupName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return }
            let newUser = User(username: name)
            currentUser = newUser
            users.append(newUser)
            signupName = ""
            saveData()
            HapticsHelper.success()
        }
        
        private func loadData() {
            // Current user
            if let decodedUser = try? JSONDecoder().decode(User.self, from: currentUserData) {
                currentUser = decodedUser
            } else {
                currentUser = UserDefaults.standard.loadCurrentUser()
            }
            // Users
            if let decodedUsers = try? JSONDecoder().decode([User].self, from: allUsersData), !decodedUsers.isEmpty {
                users = decodedUsers
            } else {
                users = UserDefaults.standard.loadUsers()
            }
            // Posts
            if let decodedPosts = try? JSONDecoder().decode([Post].self, from: postsData), !decodedPosts.isEmpty {
                posts = decodedPosts
            } else {
                posts = UserDefaults.standard.loadPosts()
            }
            // Chat
            if let decodedChat = try? JSONDecoder().decode([ChatMessage].self, from: chatData), !decodedChat.isEmpty {
                chatMessages = decodedChat
            } else {
                chatMessages = UserDefaults.standard.loadChat()
            }
            // Events
            if let decodedEvents = try? JSONDecoder().decode([AgendaEvent].self, from: eventsData), !decodedEvents.isEmpty {
                events = decodedEvents
            } else {
                events = UserDefaults.standard.loadEvents()
            }
        }
        
        private func saveData() {
            // Persist to AppStorage
            if let encodedUser = try? JSONEncoder().encode(currentUser) { currentUserData = encodedUser }
            if let encodedUsers = try? JSONEncoder().encode(users) { allUsersData = encodedUsers }
            if let encodedPosts = try? JSONEncoder().encode(posts) { postsData = encodedPosts }
            if let encodedChat = try? JSONEncoder().encode(chatMessages) { chatData = encodedChat }
            if let encodedEvents = try? JSONEncoder().encode(events) { eventsData = encodedEvents }
            // Mirror into UserDefaults
            UserDefaults.standard.saveCurrentUser(currentUser)
            UserDefaults.standard.saveUsers(users)
            UserDefaults.standard.savePosts(posts)
            UserDefaults.standard.saveChat(chatMessages)
            UserDefaults.standard.saveEvents(events)
        }
    }
    
    // MARK: - Group Feed View
    
    /// The feed view displays posts from the current user and their friends.  Users can compose new posts with
    /// images, video or audio and view existing posts.  Posts may be liked, commented on or shared.
struct GroupFeedView: View {
    let currentUser: User
    @Binding var posts: [Post]
    @Binding var users: [User]
    @Binding var chatMessages: [ChatMessage]
    
    @State private var newText = ""
    @State private var selectedMood: String = "😐"
    @State private var imageData: Data?
    @State private var videoURL: URL?
    @State private var audioURL: URL?
    @State private var isRecordingAudio = false
    @State private var audioRecorder: AVAudioRecorder?
    @State private var selectedAlbumID: UUID?
    @State private var showComposerMenu = false
    @State private var showImageCamera = false
    @State private var showVideoCamera = false
    @State private var showImageLibrary = false
    @State private var showVideoLibrary = false
    @State private var showAudioPicker = false
    
    // Computed properties for allowed users (current user + friends)
    private var allowedUsers: Set<UUID> {
        Set([currentUser.id] + (users.first(where: { $0.id == currentUser.id })?.friends ?? []))
    }
    private var filteredPosts: [Post] {
        posts.filter { allowedUsers.contains($0.authorID) }
    }
    
    var body: some View {
        NavigationView {
            VStack {
                // Compose new post
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top, spacing: 10) {
                        // Avatar
                        ZStack {
                            Circle()
                                .stroke(Theme.accent(from: currentUser.profileColorHex).opacity(0.35), lineWidth: 1)
                                .frame(width: 36, height: 36)
                            Text(String(currentUser.username.prefix(1)).uppercased())
                                .font(.footnote.bold())
                        }
                        VStack(spacing: 8) {
                            // Text field
                            TextField("Escreva algo...", text: $newText, axis: .vertical)
                                .lineLimit(1...4)
                                .textFieldStyle(CapsuleTextFieldStyle())
                            // Mood picker
                            HStack(spacing: 8) {
                                Text("Mood")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(.secondary)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 6) {
                                        ForEach(["🙂","😊","😐","😕","😢","😭","😡","😤","🤔","😴","🤒","😎","🤩","🥱","🙃","😇","🤗","🥲"], id: \.self) { m in
                                            Text(m)
                                                .font(.system(size: 18))
                                                .padding(6)
                                                .background(
                                                    RoundedRectangle(cornerRadius: 10)
                                                        .fill(Color.black.opacity(selectedMood == m ? 0.06 : 0.03))
                                                )
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 10)
                                                        .stroke(Theme.accent(from: currentUser.profileColorHex).opacity(selectedMood == m ? 0.35 : 0.12), lineWidth: 1)
                                                )
                                                .onTapGesture { selectedMood = m }
                                        }
                                    }
                                }
                            }
                        }
                        // Composer menu button
                        Button(action: { showComposerMenu = true }) {
                            Image(systemName: "plus.circle.fill").font(.system(size: 24))
                        }
                        .buttonStyle(CapsuleButtonStyle(accent: Theme.accent(from: currentUser.profileColorHex)))
                        .confirmationDialog("Adicionar conteúdo", isPresented: $showComposerMenu, titleVisibility: .visible) {
                            Button("Tirar foto") { showImageCamera = true }
                            Button("Gravar vídeo") { showVideoCamera = true }
                            Button("Escolher foto da galeria") { showImageLibrary = true }
                            Button("Escolher vídeo da galeria") { showVideoLibrary = true }
                            Button(isRecordingAudio ? "Parar gravação de áudio" : "Gravar áudio") {
                                if isRecordingAudio {
                                    audioRecorder?.stop()
                                    audioRecorder = nil
                                    isRecordingAudio = false
                                } else {
                                    let filename = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("m4a")
                                    let settings: [String: Any] = [
                                        AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                                        AVSampleRateKey: 12000,
                                        AVNumberOfChannelsKey: 1,
                                        AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
                                    ]
                                    do {
                                        try AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
                                        try AVAudioSession.sharedInstance().setActive(true)
                                        audioRecorder = try AVAudioRecorder(url: filename, settings: settings)
                                        audioRecorder?.record()
                                        audioURL = filename
                                        isRecordingAudio = true
                                    } catch {
                                        HapticsHelper.error()
                                    }
                                }
                            }
                            Button("Upload de áudio") { showAudioPicker = true }
                        }
                        // (Removed recent sticker/audio/video UI that was not present in the original code)
                        // Album picker
                        if let userAlbums = users.first(where: { $0.id == currentUser.id })?.albums, !userAlbums.isEmpty {
                            Picker("Salvar em álbum", selection: $selectedAlbumID) {
                                Text("Nenhum").tag(UUID?.none)
                                ForEach(userAlbums) { album in
                                    Text(album.title).tag(Optional(album.id))
                                }
                            }
                            .pickerStyle(MenuPickerStyle())
                        }
                        // Post button
                        Button(action: createPost) {
                            Label("Postar", systemImage: "paperplane.fill")
                        }
                        .buttonStyle(CapsuleButtonStyle(accent: Theme.accent(from: currentUser.profileColorHex), filled: true))
                        .disabled(newText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && imageData == nil && videoURL == nil && audioURL == nil)
                        .opacity((newText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && imageData == nil && videoURL == nil && audioURL == nil) ? 0.6 : 1)
                    }
                    .cardStyle(stroke: Theme.accent(from: currentUser.profileColorHex))
                    .padding(.horizontal)
                    Divider()
                    // Feed posts
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(filteredPosts) { post in
                                if let idx = posts.firstIndex(where: { $0.id == post.id }), let author = users.first(where: { $0.id == post.authorID }) {
                                    PostCell(post: $posts[idx], author: author, currentUser: currentUser, users: users, chatMessages: $chatMessages)
                                }
                            }
                        }
                        .padding(.vertical, 8)
                    }
                    .background(Theme.groupedBG)
                }
                .navigationTitle("Feed")
                .navigationBarTitleDisplayMode(.inline)
                .sheet(isPresented: $showImageCamera) {
                    ImageCameraPicker { image in
                        if let img = image { imageData = img.jpegData(compressionQuality: 0.85) }
                    }
                }
                .sheet(isPresented: $showVideoCamera) {
                    VideoCameraPicker { url in
                        if let url = url { videoURL = url }
                    }
                }
                .sheet(isPresented: $showImageLibrary) {
                    ImageLibraryPicker { image in
                        if let img = image { imageData = img.jpegData(compressionQuality: 0.85) }
                    }
                }
                .sheet(isPresented: $showVideoLibrary) {
                    VideoLibraryPicker { url in
                        if let url = url { videoURL = url }
                    }
                }
                .sheet(isPresented: $showAudioPicker) {
                    AudioDocumentPicker { url in
                        if let url = url {
                            audioURL = url
                            isRecordingAudio = false
                        }
                    }
                }
            }
        }
    }
    
    private func createPost() {
            // Determine type and associated media
            var type: MediaType = .text
            var postImageData: Data? = nil
            var postVideoURL: URL? = nil
            var postAudioURL: URL? = nil
            if let audio = audioURL {
                type = .audio
                postAudioURL = audio
            } else if let vid = videoURL {
                type = .video
                postVideoURL = vid
            } else if let img = imageData {
                type = .image
                postImageData = img
            }
            let newPost = Post(authorID: currentUser.id,
                               type: type,
                               text: newText.isEmpty ? nil : newText,
                               imageData: postImageData,
                               audioURL: postAudioURL,
                               videoURL: postVideoURL,
                               mood: selectedMood,
                               date: Date(),
                               albumID: selectedAlbumID)
            posts.insert(newPost, at: 0)
            // Reset
            newText = ""
            imageData = nil
            videoURL = nil
            if isRecordingAudio {
                audioRecorder?.stop()
                audioRecorder = nil
            }
            audioURL = nil
            isRecordingAudio = false
            selectedMood = "😐"
            selectedAlbumID = nil
            HapticsHelper.success()
        }
    }
    
    // MARK: - Post Cell
    
    /// Displays a single post.  Shows the author, date, mood, text, media and action buttons.  Also handles
    /// playing audio, liking posts, showing comments and sharing to chat.
    struct PostCell: View {
        @Binding var post: Post
        let author: User
        let currentUser: User
        let users: [User]
        @Binding var chatMessages: [ChatMessage]
        @State private var showFullImage = false
        @State private var audioPlayer: AVAudioPlayer? = nil
        @State private var showComments = false
        // Removed duplicate var showFullImage
        
        var body: some View {
            VStack(alignment: .leading, spacing: 12) {
                // Header: avatar, name, mood, date
                HStack(alignment: .center, spacing: 10) {
                    ZStack {
                        Circle().fill(Theme.accent(from: author.profileColorHex).opacity(0.15)).frame(width: 40, height: 40)
                        Text(String(author.username.prefix(1)).uppercased()).font(.subheadline.bold()).foregroundColor(Theme.accent(from: author.profileColorHex))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(author.username).font(.subheadline.weight(.semibold))
                            if !author.mood.isEmpty { Text(author.mood) }
                        }
                        Text(DateFormatter.localizedString(from: post.date, dateStyle: .short, timeStyle: .short))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                // Text
                if let text = post.text {
                    Text(text).font(.body).lineSpacing(2)
                }
                // Image
                if let data = post.imageData, let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(maxHeight: 300)
                        .clipped()
                        .cornerRadius(12)
                        .onTapGesture { showFullImage = true }
                        .fullScreenCover(isPresented: $showFullImage) {
                            ZoomableImageView(image: uiImage)
                        }
                }
                // Audio
                if let audioURL = post.audioURL {
                    HStack(spacing: 12) {
                        Image(systemName: "waveform").foregroundColor(.secondary)
                        Button(action: {
                            if let player = audioPlayer, player.isPlaying {
                                player.pause()
                            } else {
                                do {
                                    audioPlayer = try AVAudioPlayer(contentsOf: audioURL)
                                    audioPlayer?.play()
                                } catch {
                                    // ignore
                                }
                            }
                        }) {
                            Text(audioPlayer?.isPlaying == true ? "Pausar" : "Reproduzir").font(.subheadline.weight(.semibold))
                        }
                        Spacer()
                    }
                    .padding(8)
                    .background(Color.black.opacity(0.05))
                    .cornerRadius(10)
                }
                // Video
                if let videoURL = post.videoURL {
                    VideoPlayer(player: AVPlayer(url: videoURL)).frame(height: 260).cornerRadius(12)
                }
                // Action row
                HStack(spacing: 24) {
                    // Like
                    Button(action: {
                        HapticsHelper.impact()
                        if let idx = post.likedBy.firstIndex(of: currentUser.id) {
                            post.likedBy.remove(at: idx)
                        } else {
                            post.likedBy.append(currentUser.id)
                        }
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: post.likedBy.contains(currentUser.id) ? "heart.fill" : "heart").font(.system(size: 18))
                            Text("\(post.likedBy.count)").font(.caption)
                        }
                        .foregroundColor(Theme.accent(from: author.profileColorHex))
                    }
                    // Comment
                    Button(action: {
                        HapticsHelper.impact()
                        showComments = true
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "bubble.left").font(.system(size: 18))
                            Text("\(post.comments.count)").font(.caption)
                        }
                        .foregroundColor(Theme.accent(from: author.profileColorHex))
                    }
                    // Share
                    Button(action: {
                        HapticsHelper.impact()
                        let snippet = post.text ?? "Post de \(author.username)"
                        let msg = ChatMessage(senderID: currentUser.id, text: "Compartilhou um post: \(snippet)")
                        chatMessages.append(msg)
                    }) {
                        Image(systemName: "paperplane").font(.system(size: 18)).foregroundColor(Theme.accent(from: author.profileColorHex))
                    }
                    Spacer()
                }
                .sheet(isPresented: $showComments) {
                    PostCommentsView(post: $post, currentUser: currentUser, users: users)
                }
            }
            .padding()
            .background(Theme.card)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Theme.accent(from: author.profileColorHex).opacity(0.2), lineWidth: 1)
            )
            .cornerRadius(16)
            .shadow(color: Color.black.opacity(0.05), radius: 6, x: 0, y: 3)
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    } // End of PostCell
    
    // MARK: - Post Comments View
    
    /// Displays the comments for a post.  Allows liking comments, replying to comments and adding new comments.
    struct PostCommentsView: View {
        @Binding var post: Post
        let currentUser: User
        let users: [User]
        
        @State private var newComment: String = ""
        @State private var replyingTo: PostComment? = nil
        
        var body: some View {
            NavigationView {
                VStack(alignment: .leading) {
                    List {
                        ForEach(post.comments) { comment in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    if let author = users.first(where: { $0.id == comment.authorID }) {
                                        Text(author.username).font(.subheadline.weight(.semibold))
                                    }
                                    Spacer()
                                    Text(comment.date, style: .time).font(.caption).foregroundColor(.secondary)
                                }
                                Text(comment.text)
                                // Actions for comment
                                HStack(spacing: 16) {
                                    Button {
                                        if let idx = post.comments.firstIndex(where: { $0.id == comment.id }) {
                                            if let likeIdx = post.comments[idx].likedBy.firstIndex(of: currentUser.id) {
                                                post.comments[idx].likedBy.remove(at: likeIdx)
                                            } else {
                                                post.comments[idx].likedBy.append(currentUser.id)
                                            }
                                        }
                                    } label: {
                                        Text("Curtir (\(comment.likedBy.count))")
                                    }.font(.caption)
                                    Button("Responder") { replyingTo = comment }.font(.caption)
                                }
                                .foregroundColor(.secondary)
                                // Replies
                                if !comment.replies.isEmpty {
                                    VStack(alignment: .leading, spacing: 4) {
                                        ForEach(comment.replies) { reply in
                                            VStack(alignment: .leading, spacing: 2) {
                                                if let replyAuthor = users.first(where: { $0.id == reply.authorID }) {
                                                    Text("↳ \(replyAuthor.username)").font(.caption).foregroundColor(.secondary)
                                                }
                                                Text(reply.text).font(.subheadline)
                                            }
                                        }
                                    }
                                    .padding(.leading, 12)
                                }
                            }
                            .padding(.vertical, 6)
                        }
                    }
                    // Reply indicator
                    if let parent = replyingTo, let au = users.first(where: { $0.id == parent.authorID }) {
                        HStack {
                            Text("Respondendo a \(au.username)").font(.caption).foregroundColor(.secondary)
                            Spacer()
                            Button {
                                replyingTo = nil
                            } label: {
                                Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                            }
                        }
                        .padding(.horizontal)
                    }
                    // Composer
                    HStack {
                        TextField("Escreva um comentário...", text: $newComment)
                            .textFieldStyle(CapsuleTextFieldStyle())
                        Button {
                            let base = PostComment(authorID: currentUser.id, text: newComment)
                            if let parent = replyingTo, let idx = post.comments.firstIndex(where: { $0.id == parent.id }) {
                                post.comments[idx].replies.append(base)
                            } else {
                                post.comments.append(base)
                            }
                            newComment = ""
                            replyingTo = nil
                            HapticsHelper.success()
                        } label: {
                            Image(systemName: "paperplane.fill")
                        }
                        .buttonStyle(CapsuleButtonStyle(accent: Theme.accent(from: currentUser.profileColorHex), filled: true))
                        .disabled(newComment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding()
                }
                .navigationTitle("Comentários")
                .navigationBarTitleDisplayMode(.inline)
            }
        }
    }
    
    // MARK: - User Profile View
    
    /// Displays a user's profile.  Shows their header, profile picture, mood, birthday, metrics, music cards, posts, and albums.  Allows
    /// the current user to create new albums.  Uses a separate chat message array for sharing from this view.
    struct UserProfileView: View {
        @Binding var currentUser: User?
        @Binding var users: [User]
        @Binding var posts: [Post]
        @State private var showingAlbumCreator = false
        @State private var newAlbumName = ""
        @State private var profileChatTemp: [ChatMessage] = []
        
        var body: some View {
            if let user = currentUser {
                let accent = Theme.accent(from: user.profileColorHex)
                let postsCount = posts.filter { $0.authorID == user.id }.count
                let albumsCount = user.albums.count
                let friendsCount = users.first(where: { $0.id == user.id })?.friends.count ?? 0
                NavigationView {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            // Header with background and user info
                            ZStack(alignment: .bottomLeading) {
                                if let headerData = user.headerImageData, let headerImg = UIImage(data: headerData) {
                                    Image(uiImage: headerImg)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(height: 220)
                                        .clipped()
                                        .overlay(Color.black.opacity(0.35))
                                } else {
                                    Rectangle().fill(accent.opacity(0.15)).frame(height: 220)
                                }
                                HStack(alignment: .center, spacing: 16) {
                                    if let pData = user.profileImageData, let pImg = UIImage(data: pData) {
                                        Image(uiImage: pImg)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 80, height: 80)
                                            .clipShape(Circle())
                                            .overlay(Circle().stroke(accent.opacity(0.8), lineWidth: 2))
                                    } else {
                                        ZStack {
                                            Circle().fill(accent.opacity(0.15)).frame(width: 80, height: 80)
                                            Text(String(user.username.prefix(1)).uppercased()).font(.largeTitle.bold()).foregroundColor(accent)
                                        }
                                    }
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(user.username).font(.title.bold()).foregroundColor(.white)
                                        if let bday = user.birthday {
                                            Text("🎂 " + DateFormatter.localizedString(from: bday, dateStyle: .medium, timeStyle: .none)).font(.subheadline).foregroundColor(.white)
                                        }
                                        if !user.mood.isEmpty {
                                            Text(user.mood).font(.title3).foregroundColor(.white)
                                        }
                                    }
                                    Spacer()
                                }
                                .padding(.bottom, 16)
                                .padding(.horizontal)
                            }
                            .frame(maxWidth: .infinity)
                            .cornerRadius(16)
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(accent.opacity(0.2), lineWidth: 1))
                            .shadow(color: Color.black.opacity(0.05), radius: 6, x: 0, y: 3)
                            // Metrics
                            HStack(spacing: 12) {
                                MetricView(title: "Posts", value: postsCount, accent: accent)
                                MetricView(title: "Álbuns", value: albumsCount, accent: accent)
                                MetricView(title: "Amigos", value: friendsCount, accent: accent)
                            }
                            // Music cards
                            if user.appleMusicURL != nil || user.appleMusicPlaylistURL != nil {
                                VStack(alignment: .leading, spacing: 12) {
                                    Text("Músicas").font(.headline)
                                    if let song = user.appleMusicURL, !song.isEmpty {
                                        MiniMusicCard(title: "Minha música favorita", urlString: song, accent: accent)
                                    }
                                    if let playlist = user.appleMusicPlaylistURL, !playlist.isEmpty {
                                        MiniMusicCard(title: "Minha playlist", urlString: playlist, accent: accent)
                                    }
                                }
                                .padding()
                                .background(Theme.card)
                                .overlay(RoundedRectangle(cornerRadius: 16).stroke(accent.opacity(0.2), lineWidth: 1))
                                .cornerRadius(16)
                                .shadow(color: Color.black.opacity(0.05), radius: 6, x: 0, y: 3)
                            }
                            // Posts list
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Postagens").font(.headline)
                                if postsCount == 0 {
                                    Text("Nenhum post ainda.").foregroundColor(.secondary)
                                } else {
                                    LazyVStack(spacing: 12) {
                                        ForEach(posts.filter { $0.authorID == user.id }) { post in
                                            if let idx = posts.firstIndex(where: { $0.id == post.id }) {
                                                PostCell(post: $posts[idx], author: user, currentUser: user, users: users, chatMessages: $profileChatTemp)
                                            }
                                        }
                                    }
                                }
                            }
                            .padding()
                            .background(Theme.card)
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(accent.opacity(0.2), lineWidth: 1))
                            .cornerRadius(16)
                            .shadow(color: Color.black.opacity(0.05), radius: 6, x: 0, y: 3)
                            // Albums list
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Text("Álbuns").font(.headline)
                                    Spacer()
                                    if user.id == currentUser?.id {
                                        Button(action: { showingAlbumCreator = true }) {
                                            Image(systemName: "plus.circle.fill").font(.title3).foregroundColor(accent)
                                        }
                                    }
                                }
                                if user.albums.isEmpty {
                                    Text("Nenhum álbum.").foregroundColor(.secondary)
                                } else {
                                    LazyVStack(spacing: 8) {
                                        ForEach(user.albums) { album in
                                            NavigationLink(destination: AlbumDetailView(album: binding(for: album), currentUser: $currentUser, posts: $posts)) {
                                                AlbumRow(album: album, accent: accent)
                                            }
                                        }
                                    }
                                }
                            }
                            .padding()
                            .background(Theme.card)
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(accent.opacity(0.2), lineWidth: 1))
                            .cornerRadius(16)
                            .shadow(color: Color.black.opacity(0.05), radius: 6, x: 0, y: 3)
                        }
                        .padding()
                        .background(Theme.groupedBG)
                    }
                    .navigationTitle("Perfil")
                    .sheet(isPresented: $showingAlbumCreator) {
                        NavigationView {
                            VStack {
                                Text("Novo Álbum").font(.headline)
                                TextField("Nome do álbum", text: $newAlbumName)
                                    .textFieldStyle(RoundedBorderTextFieldStyle())
                                    .padding()
                                Button("Criar") {
                                    createAlbum(named: newAlbumName)
                                    newAlbumName = ""
                                    showingAlbumCreator = false
                                }.padding()
                                Spacer()
                            }
                            .navigationTitle("Criar Álbum")
                            .toolbar {
                                ToolbarItem(placement: .cancellationAction) {
                                    Button("Cancelar") {
                                        showingAlbumCreator = false
                                        newAlbumName = ""
                                    }
                                }
                            }
                        }
                    }
                }
            } else {
                Text("Usuário não encontrado.")
            }
        }
        
        private func binding(for album: Album) -> Binding<Album> {
            guard let userIndex = users.firstIndex(where: { $0.id == currentUser?.id }), let albumIndex = users[userIndex].albums.firstIndex(where: { $0.id == album.id }) else {
                return .constant(album)
            }
            return Binding(get: { users[userIndex].albums[albumIndex] }, set: { newValue in
                users[userIndex].albums[albumIndex] = newValue
                currentUser = users[userIndex]
            })
        }
        
        private func createAlbum(named name: String) {
            let trimmed = name.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { return }
            let newAlbum = Album(title: trimmed)
            if let index = users.firstIndex(where: { $0.id == currentUser?.id }) {
                users[index].albums.append(newAlbum)
                currentUser = users[index]
            }
        }
    }
    
    // MARK: - Chat View
    
    /// Displays the group chat.  Shows messages with reply support and allows composing new messages.
    struct ChatView: View {
        let currentUser: User
        @Binding var chatMessages: [ChatMessage]
        @Binding var users: [User]
        @State private var newMessage = ""
        @State private var replyToMessage: ChatMessage? = nil
        
        var body: some View {
            NavigationView {
                VStack {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 8) {
                            ForEach(chatMessages) { msg in
                                if let sender = users.first(where: { $0.id == msg.senderID }) {
                                    let replyPreview: String? = {
                                        if let replyID = msg.replyToMessageID, let original = chatMessages.first(where: { $0.id == replyID }) {
                                            return original.text
                                        }
                                        return nil
                                    }()
                                    ChatBubble(isMe: msg.senderID == currentUser.id,
                                               accent: Theme.accent(from: sender.profileColorHex),
                                               text: msg.text,
                                               profileImageData: sender.profileImageData,
                                               replyPreview: replyPreview)
                                    .contextMenu {
                                        Button("Responder") { replyToMessage = msg }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal)
                    }
                    .background(Theme.groupedBG)
                    VStack(alignment: .leading, spacing: 4) {
                        if let replyMsg = replyToMessage, let sender = users.first(where: { $0.id == replyMsg.senderID }) {
                            HStack {
                                Text("Respondendo a \(sender.username): \(replyMsg.text)").font(.caption).lineLimit(1).foregroundColor(.secondary)
                                Spacer()
                                Button(action: { replyToMessage = nil }) {
                                    Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                                }
                            }
                            .padding(6)
                            .background(Theme.card)
                            .cornerRadius(8)
                        }
                        HStack {
                            TextField("Mensagem...", text: $newMessage)
                                .textFieldStyle(CapsuleTextFieldStyle())
                            Button(action: sendMessage) {
                                Label("Enviar", systemImage: "paperplane.fill")
                            }
                            .buttonStyle(CapsuleButtonStyle(accent: Theme.accent(from: currentUser.profileColorHex), filled: true))
                        }
                    }
                    .cardStyle(stroke: Theme.accent(from: currentUser.profileColorHex))
                    .padding()
                }
                .navigationTitle("Chat")
                .navigationBarTitleDisplayMode(.inline)
            }
        }
        
        private func sendMessage() {
            let trimmed = newMessage.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            let msg = ChatMessage(senderID: currentUser.id, text: trimmed, replyToMessageID: replyToMessage?.id)
            chatMessages.append(msg)
            newMessage = ""
            replyToMessage = nil
            HapticsHelper.success()
        }
    }
    
    // MARK: - Agenda View
    
    /// Displays the shared agenda with a calendar.  Users can view events for a selected day, add new events and edit or delete existing events.
    struct AgendaView: View {
        let currentUser: User
        @Binding var users: [User]
        @Binding var events: [AgendaEvent]
        @Binding var posts: [Post]
        
        @State private var selectedDate: Date = Date()
        @State private var showCreator = false
        @State private var newTitle: String = ""
        @State private var newDate: Date = Date()
        @State private var newDescription: String = ""
        @State private var editingEvent: AgendaEvent? = nil
        @State private var showEdit = false
        @State private var editTitle: String = ""
        @State private var editDate: Date = Date()
        @State private var editDescription: String = ""
        
        var body: some View {
            NavigationView {
                VStack(spacing: 0) {
                    DatePicker("", selection: $selectedDate, displayedComponents: [.date])
                        .datePickerStyle(.graphical)
                        .padding(.horizontal)
                        .background(Theme.card)
                        .cornerRadius(12)
                        .padding()
                    List {
                        let dayEvents = eventsForSelectedDay
                        if dayEvents.isEmpty {
                            Text("Nenhum evento neste dia.").foregroundColor(.secondary)
                        } else {
                            ForEach(dayEvents) { event in
                                NavigationLink(destination: EventDetailView(event: binding(for: event), currentUser: currentUser, users: $users)) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(event.title).font(.headline)
                                        HStack(spacing: 6) {
                                            Image(systemName: "calendar")
                                            Text(event.date, style: .date)
                                            Text(event.date, style: .time)
                                        }.font(.caption).foregroundColor(.secondary)
                                    }
                                }
                                .contextMenu {
                                    Button("Editar") { beginEdit(event) }
                                    Button("Excluir", role: .destructive) { delete(event) }
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                    .background(Theme.groupedBG)
                }
                .navigationTitle("Agenda")
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button {
                            newTitle = ""
                            newDescription = ""
                            newDate = startOfHour(for: selectedDate)
                            showCreator = true
                        } label: {
                            Image(systemName: "plus")
                        }
                    }
                }
                .sheet(isPresented: $showCreator) {
                    NavigationView {
                        Form {
                            Section(header: Text("Título")) { TextField("Título", text: $newTitle) }
                            Section(header: Text("Data e hora")) { DatePicker("Início", selection: $newDate) }
                            Section(header: Text("Descrição")) {
                                TextEditor(text: $newDescription).frame(height: 120)
                            }
                        }
                        .navigationTitle("Novo evento")
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Salvar") {
                                    let evt = AgendaEvent(title: newTitle, date: newDate, description: newDescription.isEmpty ? nil : newDescription, createdBy: currentUser.id)
                                    events.append(evt)
                                    // Post to feed
                                    let when = DateFormatter.localizedString(from: newDate, dateStyle: .short, timeStyle: .short)
                                    let text = "\(currentUser.username) adicionou um evento: \(newTitle) em \(when)"
                                    let post = Post(authorID: currentUser.id, type: .text, text: text, mood: currentUser.mood)
                                    posts.insert(post, at: 0)
                                    newTitle = ""
                                    newDescription = ""
                                    newDate = startOfHour(for: selectedDate)
                                    showCreator = false
                                }.disabled(newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            }
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Cancelar") { showCreator = false }
                            }
                        }
                    }
                }
                .sheet(isPresented: $showEdit) {
                    NavigationView {
                        Form {
                            Section(header: Text("Título")) { TextField("Título", text: $editTitle) }
                            Section(header: Text("Data e hora")) { DatePicker("Início", selection: $editDate) }
                            Section(header: Text("Descrição")) {
                                TextEditor(text: $editDescription).frame(height: 120)
                            }
                        }
                        .navigationTitle("Editar evento")
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Salvar") {
                                    guard let id = editingEvent?.id, let idx = events.firstIndex(where: { $0.id == id }) else {
                                        showEdit = false
                                        return
                                    }
                                    events[idx].title = editTitle
                                    events[idx].date = editDate
                                    events[idx].description = editDescription.isEmpty ? nil : editDescription
                                    showEdit = false
                                }.disabled(editTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            }
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Cancelar") { showEdit = false }
                            }
                        }
                    }
                }
            }
        }
        
        private var eventsForSelectedDay: [AgendaEvent] {
            events.filter { Calendar.current.isDate($0.date, inSameDayAs: selectedDate) }.sorted { $0.date < $1.date }
        }
        
        private func startOfHour(for date: Date) -> Date {
            let cal = Calendar.current
            let comps = cal.dateComponents([.year, .month, .day, .hour], from: date)
            return cal.date(from: comps) ?? date
        }
        
        private func beginEdit(_ event: AgendaEvent) {
            editingEvent = event
            editTitle = event.title
            editDate = event.date
            editDescription = event.description ?? ""
            showEdit = true
        }
        
        private func delete(_ event: AgendaEvent) {
            if let idx = events.firstIndex(where: { $0.id == event.id }) {
                events.remove(at: idx)
            }
        }
        
        private func binding(for event: AgendaEvent) -> Binding<AgendaEvent> {
            guard let index = events.firstIndex(where: { $0.id == event.id }) else {
                return .constant(event)
            }
            return Binding(get: { events[index] }, set: { events[index] = $0 })
        }
    }
    
    // MARK: - Event Detail View
    
    /// Shows details of an agenda event and allows commenting on the event.
    struct EventDetailView: View {
        @Binding var event: AgendaEvent
        let currentUser: User
        @Binding var users: [User]
        @State private var newComment: String = ""
        var body: some View {
            VStack(alignment: .leading) {
                Text(event.title).font(.title2.weight(.bold)).padding(.bottom, 2)
                Text(event.date, style: .date).font(.subheadline).foregroundColor(.secondary)
                if let desc = event.description {
                    Text(desc).padding(.vertical, 8)
                }
                Divider()
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(event.comments) { comment in
                            if let sender = users.first(where: { $0.id == comment.senderID }) {
                                ChatBubble(isMe: comment.senderID == currentUser.id,
                                           accent: Theme.accent(from: currentUser.profileColorHex),
                                           text: comment.text,
                                           profileImageData: sender.profileImageData,
                                           replyPreview: nil)
                            }
                        }
                    }
                }
                Spacer()
                HStack {
                    TextField("Comentário...", text: $newComment).textFieldStyle(CapsuleTextFieldStyle())
                    Button(action: {
                        let trimmed = newComment.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        let comment = ChatMessage(senderID: currentUser.id, text: trimmed)
                        event.comments.append(comment)
                        newComment = ""
                    }) {
                        Image(systemName: "paperplane.fill")
                    }.buttonStyle(CapsuleButtonStyle(accent: Theme.accent(from: currentUser.profileColorHex), filled: true))
                }.padding()
            }.padding().navigationTitle("Evento").navigationBarTitleDisplayMode(.inline)
        }
    }
    
    // MARK: - Settings View
    
    /// Provides a settings interface where the user can edit their profile, Apple Music links, colors, friends, and other information.  The
    /// sections are ordered according to the requirements.
    struct SettingsView: View {
        @Binding var currentUser: User?
        @Binding var users: [User]
        @Binding var toastText: String?
        @Binding var isSharingQR: Bool
        @Binding var qrImageToShare: UIImage?
        
        @State private var draftName: String = ""
        @State private var draftColor: Color = .white
        @State private var draftMusicURL: String = ""
        @State private var draftPlaylistURL: String = ""
        @State private var draftProfileImageData: Data? = nil
        @State private var draftHeaderImageData: Data? = nil
        @State private var draftBirthday: Date = Date()
        @State private var selectedProfilePhotoItem: PhotosPickerItem?
        @State private var selectedHeaderPhotoItem: PhotosPickerItem?
        @State private var friendCode: String = ""
        @State private var isScanning: Bool = false
        
        var body: some View {
            NavigationView {
                Form {
                    // Identity
                    Section(header: Text("Identidade")) {
                        TextField("Nome de usuário", text: $draftName).autocorrectionDisabled().textInputAutocapitalization(.words)
                    }
                    // Birthday
                    Section(header: Text("Data de aniversário")) {
                        DatePicker("Data", selection: $draftBirthday, displayedComponents: [.date])
                    }
                    // Profile image
                    Section(header: Text("Foto de perfil")) {
                        HStack(spacing: 16) {
                            if let data = draftProfileImageData, let img = UIImage(data: data) {
                                Image(uiImage: img).resizable().scaledToFill().frame(width: 80, height: 80).clipShape(Circle()).overlay(Circle().stroke(draftColor, lineWidth: 1))
                            } else {
                                ZStack {
                                    Circle().fill(Color.gray.opacity(0.15)).frame(width: 80, height: 80)
                                    Image(systemName: "person.crop.circle").font(.system(size: 40)).foregroundColor(.secondary)
                                }
                            }
                            VStack(alignment: .leading) {
                                PhotosPicker(selection: $selectedProfilePhotoItem, matching: .images) {
                                    Label("Selecionar foto", systemImage: "photo")
                                }
                                .onChange(of: selectedProfilePhotoItem) { item in
                                    Task {
                                        if let data = try? await item?.loadTransferable(type: Data.self) { draftProfileImageData = data }
                                    }
                                }
                                if draftProfileImageData != nil {
                                    Button("Remover foto") { draftProfileImageData = nil }.foregroundColor(.red)
                                }
                            }
                        }
                    }
                    // Header image
                    Section(header: Text("Plano de fundo do perfil")) {
                        VStack(alignment: .leading, spacing: 8) {
                            if let data = draftHeaderImageData, let img = UIImage(data: data) {
                                Image(uiImage: img).resizable().scaledToFill().frame(height: 120).clipped().overlay(Color.black.opacity(0.25)).overlay(RoundedRectangle(cornerRadius: 8).stroke(draftColor.opacity(0.35), lineWidth: 1))
                            } else {
                                ZStack {
                                    Rectangle().fill(Color.gray.opacity(0.1)).frame(height: 120).overlay(RoundedRectangle(cornerRadius: 8).stroke(draftColor.opacity(0.35), lineWidth: 1))
                                    Image(systemName: "photo.fill").font(.system(size: 40)).foregroundColor(.secondary)
                                }
                            }
                            PhotosPicker(selection: $selectedHeaderPhotoItem, matching: .images) { Label("Selecionar cabeçalho", systemImage: "photo") }
                                .onChange(of: selectedHeaderPhotoItem) { item in
                                    Task {
                                        if let data = try? await item?.loadTransferable(type: Data.self) { draftHeaderImageData = data }
                                    }
                                }
                            if draftHeaderImageData != nil {
                                Button("Remover cabeçalho") { draftHeaderImageData = nil }.foregroundColor(.red)
                            }
                        }
                    }
                    // Apple Music
                    Section(header: Text("Apple Music")) {
                        TextField("Link da música", text: $draftMusicURL).textInputAutocapitalization(.never).autocorrectionDisabled()
                        TextField("Link da playlist", text: $draftPlaylistURL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    }
                    // Profile color
                    Section(header: Text("Cor do perfil")) {
                        ColorPicker("Cor de destaque", selection: $draftColor)
                        HStack {
                            Text("Prévia")
                            Spacer()
                            Capsule().fill(draftColor.opacity(0.15)).frame(width: 80, height: 16).overlay(Capsule().stroke(draftColor.opacity(0.35), lineWidth: 1))
                        }
                    }
                    // Invite code
                    Section(header: Text("Meu código")) {
                        if let code = currentUser?.inviteCode {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Text(code).font(.title2.monospacedDigit())
                                    Spacer()
                                    Button {
                                        UIPasteboard.general.string = code
                                        toastText = "Código copiado!"
                                        HapticsHelper.success()
                                    } label: { Label("Copiar", systemImage: "doc.on.doc") }
                                        .buttonStyle(.bordered)
                                }
                                HStack(alignment: .center, spacing: 16) {
                                    if let img = QRHelper.makeQRCode(from: code) {
                                        Image(uiImage: img).resizable().interpolation(.none).scaledToFit().frame(width: 120, height: 120).overlay(RoundedRectangle(cornerRadius: 8).stroke(draftColor.opacity(0.35), lineWidth: 1))
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 8) {
                                        Button {
                                            qrImageToShare = QRHelper.makeQRCode(from: code)
                                            isSharingQR = true
                                        } label: { Label("Compartilhar QR", systemImage: "square.and.arrow.up") }
                                        Button { isScanning = true } label: { Label("Escanear QR", systemImage: "qrcode.viewfinder") }
                                    }
                                }
                            }
                        } else {
                            Text("Código indisponível").foregroundColor(.secondary)
                        }
                    }
                    // Add friend
                    Section(header: Text("Adicionar amigo"), footer: Text("Limite de até 10 amigos.")) {
                        HStack {
                            TextField("Código de 8 caracteres", text: $friendCode).textInputAutocapitalization(.never).autocorrectionDisabled()
                            Button(action: addFriendByCode) { Label("Adicionar", systemImage: "person.badge.plus") }
                                .buttonStyle(.borderedProminent)
                        }
                    }
                    // Friends list
                    Section(header: Text("Amigos")) {
                        let myFriends = users.first(where: { $0.id == currentUser?.id })?.friends ?? []
                        ForEach(myFriends, id: \.self) { fid in
                            if let friend = users.first(where: { $0.id == fid }) {
                                HStack {
                                    Text(friend.username)
                                    Spacer()
                                    Button(role: .destructive) {
                                        removeFriend(fid)
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                }
                            }
                        }
                        if myFriends.isEmpty {
                            Text("Nenhum amigo ainda.").foregroundColor(.secondary)
                        }
                    }
                    // Save button
                    Section {
                        Button(action: save) {
                            Label("Salvar alterações", systemImage: "checkmark.circle.fill")
                        }
                        .buttonStyle(CapsuleButtonStyle(accent: draftColor, filled: true))
                        .controlSize(.large)
                        .disabled(!canSave)
                    }
                }
                .navigationTitle("Configurações")
                .scrollContentBackground(.hidden)
                .background(Theme.groupedBG)
                .sheet(isPresented: $isScanning) {
                    QRScannerView { code in
                        isScanning = false
                        friendCode = code
                    }
                }
            }
            .onAppear {
                if let u = currentUser {
                    draftName = u.username
                    draftColor = Color(hex: u.profileColorHex) ?? .white
                    draftMusicURL = u.appleMusicURL ?? ""
                    draftPlaylistURL = u.appleMusicPlaylistURL ?? ""
                    draftProfileImageData = u.profileImageData
                    draftHeaderImageData = u.headerImageData
                    draftBirthday = u.birthday ?? Date()
                }
            }
        }
        
        private var canSave: Bool {
            guard currentUser != nil else { return false }
            return !draftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        
        private func save() {
            guard let id = currentUser?.id, let idx = users.firstIndex(where: { $0.id == id }) else { return }
            users[idx].username = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
            users[idx].profileColorHex = draftColor.toHex ?? "#FFFFFF"
            users[idx].appleMusicURL = draftMusicURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : draftMusicURL
            users[idx].appleMusicPlaylistURL = draftPlaylistURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : draftPlaylistURL
            users[idx].profileImageData = draftProfileImageData
            users[idx].headerImageData = draftHeaderImageData
            users[idx].birthday = draftBirthday
            scheduleBirthdayNotification(for: users[idx])
            currentUser = users[idx]
            toastText = "Perfil salvo"
            HapticsHelper.success()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { toastText = nil }
        }
        
        // Friendship operations
        private func addFriendByCode() {
            guard let me = currentUser, let myIdx = users.firstIndex(where: { $0.id == me.id }) else { return }
            let code = friendCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            guard code.count == 8 else {
                toastText = "Código inválido"; HapticsHelper.error(); return
            }
            if users[myIdx].friends.count >= 10 {
                toastText = "Limite de amigos atingido"; HapticsHelper.error(); return
            }
            guard let friend = users.first(where: { $0.inviteCode == code }) else {
                toastText = "Código não encontrado"; HapticsHelper.error(); return
            }
            if friend.id == me.id {
                toastText = "Não pode adicionar a si mesmo"; HapticsHelper.error(); return
            }
            if users[myIdx].friends.contains(friend.id) {
                toastText = "Já é seu amigo"; HapticsHelper.impact(); return
            }
            users[myIdx].friends.append(friend.id)
            currentUser = users[myIdx]
            friendCode = ""
            toastText = "Amigo adicionado!"
            HapticsHelper.success()
        }
        
        private func removeFriend(_ id: UUID) {
            guard let me = currentUser, let myIdx = users.firstIndex(where: { $0.id == me.id }) else { return }
            users[myIdx].friends.removeAll { $0 == id }
            currentUser = users[myIdx]
            toastText = "Amigo removido"; HapticsHelper.impact()
        }
        // End of SettingsView
    }
    
    // MARK: - Preview
    
#if DEBUG
    struct ContentView_Previews: PreviewProvider {
        static var previews: some View {
            ContentView()
        }
    }
#endif
    
    
    // --- Additional State/Variables for ContentView as per instructions ---
    // Moved out of extension and into ContentView as per Swift rules.
    
    // MARK: - Type Stubs (Add your actual implementations or import modules as needed)
    // MARK: - Type Stubs (Add your actual implementations or import modules as needed)
    // (Sticker struct and other modifications reverted to original state)


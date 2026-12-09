import SwiftUI
import MapKit

struct Post: Identifiable, Codable {
    let id = UUID()
    let text: String?
    let imageData: Data?
    let date: Date
    let location: CLLocationCoordinate2D?
}

class AppViewModel: ObservableObject {
    @Published var username: String = UserDefaults.standard.string(forKey: "username") ?? "Usuário"
    @Published var posts: [Post] = []
    @Published var selectedTab = 0
    @Published var pins: [CLLocationCoordinate2D] = []

    init() {
        loadPosts()
        loadPins()
    }

    func addPost(text: String?, image: UIImage?, location: CLLocationCoordinate2D?) {
        let imageData = image?.jpegData(compressionQuality: 0.8)
        let post = Post(text: text, imageData: imageData, date: Date(), location: location)
        posts.insert(post, at: 0)
        savePosts()
    }

    func savePosts() {
        if let encoded = try? JSONEncoder().encode(posts) {
            UserDefaults.standard.set(encoded, forKey: "posts")
        }
    }

    func loadPosts() {
        if let data = UserDefaults.standard.data(forKey: "posts"),
           let decoded = try? JSONDecoder().decode([Post].self, from: data) {
            posts = decoded
        }
    }

    func addPin(_ coordinate: CLLocationCoordinate2D) {
        pins.append(coordinate)
        savePins()
    }

    func savePins() {
        let coords = pins.map { ["lat": $0.latitude, "lon": $0.longitude] }
        UserDefaults.standard.set(coords, forKey: "pins")
    }

    func loadPins() {
        if let saved = UserDefaults.standard.array(forKey: "pins") as? [[String: Double]] {
            pins = saved.compactMap { dict in
                if let lat = dict["lat"], let lon = dict["lon"] {
                    return CLLocationCoordinate2D(latitude: lat, longitude: lon)
                }
                return nil
            }
        }
    }
}

struct ContentView: View {
    @StateObject var viewModel = AppViewModel()
    @State private var newText = ""
    @State private var selectedImage: UIImage?
    @State private var showImagePicker = false
    @State private var region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 0, longitude: 0), span: MKCoordinateSpan(latitudeDelta: 100, longitudeDelta: 100))

    var body: some View {
        TabView(selection: $viewModel.selectedTab) {

            NavigationView {
                VStack {
                    HStack {
                        TextField("Escreva algo...", text: $newText, axis: .vertical)
                            .textFieldStyle(.roundedBorder)
                            .padding()
                            .lineLimit(3...10)

                        Button(action: { showImagePicker = true }) {
                            Image(systemName: "photo")
                                .font(.title)
                        }
                        .padding()
                    }

                    if let image = selectedImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(height: 150)
                            .padding(.horizontal)
                    }

                    Button("Postar") {
                        viewModel.addPost(text: newText, image: selectedImage, location: nil)
                        newText = ""
                        selectedImage = nil
                    }
                    .padding()

                    List(viewModel.posts) { post in
                        VStack(alignment: .leading) {
                            if let text = post.text {
                                Text(text)
                            }
                            if let data = post.imageData, let uiimg = UIImage(data: data) {
                                Image(uiImage: uiimg)
                                    .resizable()
                                    .scaledToFit()
                                    .cornerRadius(10)
                            }
                            Text(post.date, style: .date)
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                    }
                }
                .navigationTitle("Olá, \(viewModel.username)")
            }
            .tabItem {
                Label("Feed", systemImage: "house")
            }
            .tag(0)

            NavigationView {
                VStack {
                    Text("Feed de Fotos")
                        .font(.headline)
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))]) {
                            ForEach(viewModel.posts.filter { $0.imageData != nil }) { post in
                                if let data = post.imageData, let img = UIImage(data: data) {
                                    Image(uiImage: img)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 100, height: 100)
                                        .clipped()
                                }
                            }
                        }
                    }
                }
                .navigationTitle("Fotos")
            }
            .tabItem {
                Label("Fotos", systemImage: "photo.on.rectangle")
            }
            .tag(1)

            Button(action: {
                viewModel.selectedTab = 0
            }) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 50))
                    .foregroundColor(.blue)
            }
            .padding(.bottom, 30)
            .tabItem {
                EmptyView()
            }
            .tag(2)

            NavigationView {
                Map(coordinateRegion: $region, annotationItems: viewModel.pins, annotationContent: { coord in
                    MapPin(coordinate: coord)
                })
                .onTapGesture { location in
                    let loc = region.center
                    viewModel.addPin(loc)
                }
                .navigationTitle("Por onde andei")
            }
            .tabItem {
                Label("Mapa", systemImage: "map")
            }
            .tag(3)

            NavigationView {
                VStack(spacing: 20) {
                    Text("Nome de usuário: \(viewModel.username)")
                        .font(.title3)
                    TextField("Novo nome de usuário", text: $viewModel.username)
                        .textFieldStyle(.roundedBorder)
                        .padding(.horizontal)
                    Button("Salvar") {
                        UserDefaults.standard.set(viewModel.username, forKey: "username")
                    }
                }
                .padding()
                .navigationTitle("Configurações")
            }
            .tabItem {
                Label("Config", systemImage: "gearshape")
            }
            .tag(4)
        }
        .sheet(isPresented: $showImagePicker) {
            ImagePicker(image: $selectedImage)
        }
    }
}

struct ImagePicker: UIViewControllerRepresentable {
    @Environment(\.presentationMode) var presentationMode
    @Binding var image: UIImage?

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: ImagePicker

        init(_ parent: ImagePicker) {
            self.parent = parent
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let uiImage = info[.originalImage] as? UIImage {
                parent.image = uiImage
            }
            parent.presentationMode.wrappedValue.dismiss()
        }
    }
}

@main
struct IntrovertidoApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

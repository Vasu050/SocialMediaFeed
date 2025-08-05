import UIKit
import Combine

// MARK: - Models
struct User: Codable, Identifiable {
    let id: String
    let username: String
    let displayName: String
    let avatarURL: String?
    
    init(id: String = UUID().uuidString, username: String, displayName: String, avatarURL: String? = nil) {
        self.id = id
        self.username = username
        self.displayName = displayName
        self.avatarURL = avatarURL
    }
}

enum PostType: String, Codable {
    case text
    case image
    case video
}

struct Post: Codable, Identifiable, Equatable {
    let id: String
    let user: User
    let content: String
    let type: PostType
    let mediaURL: String?
    let timestamp: Date
    var likesCount: Int
    var retweetsCount: Int
    let commentsCount: Int
    var isLiked: Bool = false
    var isRetweeted: Bool = false
    
    static func == (lhs: Post, rhs: Post) -> Bool {
        return lhs.id == rhs.id && 
               lhs.isLiked == rhs.isLiked && 
               lhs.isRetweeted == rhs.isRetweeted &&
               lhs.likesCount == rhs.likesCount &&
               lhs.retweetsCount == rhs.retweetsCount
    }
    
    init(id: String = UUID().uuidString, user: User, content: String, type: PostType = .text, mediaURL: String? = nil, timestamp: Date = Date(), likesCount: Int = 0, retweetsCount: Int = 0, commentsCount: Int = 0) {
        self.id = id
        self.user = user
        self.content = content
        self.type = type
        self.mediaURL = mediaURL
        self.timestamp = timestamp
        self.likesCount = likesCount
        self.retweetsCount = retweetsCount
        self.commentsCount = commentsCount
    }
}

// MARK: - Network Service
protocol NetworkServiceProtocol {
    func fetchPosts(page: Int) -> AnyPublisher<[Post], Error>
    func likePost(_ postId: String) -> AnyPublisher<Bool, Error>
    func retweetPost(_ postId: String) -> AnyPublisher<Bool, Error>
}

class NetworkService: NetworkServiceProtocol {
    func fetchPosts(page: Int) -> AnyPublisher<[Post], Error> {
        // Simulate network delay and return mock data
        let posts = page < 3 ? generateMockPosts(page: page) : []
        return Just(posts)
            .delay(for: .seconds(1), scheduler: DispatchQueue.global())
            .setFailureType(to: Error.self)
            .eraseToAnyPublisher()
    }
    
    func likePost(_ postId: String) -> AnyPublisher<Bool, Error> {
        return Just(true)
            .delay(for: .milliseconds(500), scheduler: DispatchQueue.global())
            .setFailureType(to: Error.self)
            .eraseToAnyPublisher()
    }
    
    func retweetPost(_ postId: String) -> AnyPublisher<Bool, Error> {
        return Just(true)
            .delay(for: .milliseconds(500), scheduler: DispatchQueue.global())
            .setFailureType(to: Error.self)
            .eraseToAnyPublisher()
    }
    
    private func generateMockPosts(page: Int) -> [Post] {
        let users = [
            User(username: "john_doe", displayName: "John Doe"),
            User(username: "jane_smith", displayName: "Jane Smith"),
            User(username: "tech_guru", displayName: "Tech Guru"),
            User(username: "design_lover", displayName: "Design Lover")
        ]
        
        let contents = [
            "Just shipped a new feature! 🚀 This has been months in the making and I'm so excited to share it with everyone!",
            "Beautiful sunset today ✨ Sometimes you need to step back and appreciate the simple things in life.",
            "Check out this amazing architecture pattern! MVVM + Combine makes iOS development so much cleaner and more maintainable.",
            "SwiftUI + Combine = ❤️ The future of iOS development is here and it's beautiful!",
            "Working on something exciting... Can't wait to share more details soon! 🔥",
            "The future of mobile development looks bright! New frameworks and tools are making development faster and more enjoyable.",
            "Clean code is not written by following a set of rules. You don't become a software craftsman by learning a list of heuristics. Clean code is written by caring about your craft.",
            "First, solve the problem. Then, write the code. This simple principle has saved me countless hours of debugging."
        ]
        
        let mediaUrls = [
            "https://picsum.photos/400/300?random=\(page * 10 + 1)",
            "https://picsum.photos/400/400?random=\(page * 10 + 2)",
            "https://picsum.photos/600/400?random=\(page * 10 + 3)"
        ]
        
        return (0..<10).map { index in
            let user = users[index % users.count]
            let content = contents[index % contents.count]
            let hasMedia = index % 3 == 0
            let postType: PostType = hasMedia ? (index % 6 == 0 ? .video : .image) : .text
            
            return Post(
                user: user,
                content: content,
                type: postType,
                mediaURL: hasMedia ? mediaUrls[index % mediaUrls.count] : nil,
                timestamp: Date().addingTimeInterval(-Double(index * 3600 + page * 36000)),
                likesCount: Int.random(in: 0...1000),
                retweetsCount: Int.random(in: 0...500),
                commentsCount: Int.random(in: 0...200)
            )
        }
    }
}

// MARK: - Feed Item Protocol (Plugin System)
protocol FeedItemViewProtocol: UIView {
    func configure(with post: Post)
    static var reuseIdentifier: String { get }
}

// MARK: - Feed ViewModel
class FeedViewModel: ObservableObject {
    @Published var posts: [Post] = []
    @Published var isLoading = false
    @Published var isRefreshing = false
    @Published var error: String?
    @Published var hasMorePages = true
    
    private var cancellables = Set<AnyCancellable>()
    private let networkService: NetworkServiceProtocol
    private var currentPage = 0
    
    init(networkService: NetworkServiceProtocol = NetworkService()) {
        self.networkService = networkService
    }
    
    func loadInitialPosts() {
        guard !isLoading else { return }
        
        isLoading = true
        error = nil
        currentPage = 0
        
        networkService.fetchPosts(page: currentPage)
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { [weak self] completion in
                    self?.isLoading = false
                    if case .failure(let error) = completion {
                        self?.error = error.localizedDescription
                    }
                },
                receiveValue: { [weak self] newPosts in
                    self?.posts = newPosts
                    self?.currentPage += 1
                }
            )
            .store(in: &cancellables)
    }
    
    func refreshPosts() {
        guard !isRefreshing else { return }
        
        isRefreshing = true
        error = nil
        currentPage = 0
        
        networkService.fetchPosts(page: currentPage)
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { [weak self] completion in
                    self?.isRefreshing = false
                    if case .failure(let error) = completion {
                        self?.error = error.localizedDescription
                    }
                },
                receiveValue: { [weak self] newPosts in
                    self?.posts = newPosts
                    self?.currentPage += 1
                }
            )
            .store(in: &cancellables)
    }
    
    func loadMorePosts() {
        guard !isLoading && hasMorePages else { return }
        
        isLoading = true
        
        networkService.fetchPosts(page: currentPage)
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { [weak self] completion in
                    self?.isLoading = false
                    if case .failure(let error) = completion {
                        self?.error = error.localizedDescription
                    }
                },
                receiveValue: { [weak self] newPosts in
                    if newPosts.isEmpty {
                        self?.hasMorePages = false
                    } else {
                        self?.posts.append(contentsOf: newPosts)
                        self?.currentPage += 1
                    }
                }
            )
            .store(in: &cancellables)
    }
    
    func likePost(at index: Int) {
        guard index < posts.count else { return }
        
        let post = posts[index]
        let originalLikeStatus = post.isLiked
        let originalLikesCount = post.likesCount
        
        // Optimistic update
        posts[index].isLiked.toggle()
        posts[index].likesCount += posts[index].isLiked ? 1 : -1
        
        networkService.likePost(post.id)
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { [weak self] completion in
                    if case .failure(let error) = completion {
                        print("Failed to like post: \(error)")
                        // Revert optimistic update
                        if let strongSelf = self, index < strongSelf.posts.count {
                            strongSelf.posts[index].isLiked = originalLikeStatus
                            strongSelf.posts[index].likesCount = originalLikesCount
                        }
                    }
                },
                receiveValue: { _ in }
            )
            .store(in: &cancellables)
    }
    
    func retweetPost(at index: Int) {
        guard index < posts.count else { return }
        
        let post = posts[index]
        let originalRetweetStatus = post.isRetweeted
        let originalRetweetCount = post.retweetsCount
        
        // Optimistic update
        posts[index].isRetweeted.toggle()
        posts[index].retweetsCount += posts[index].isRetweeted ? 1 : -1
        
        networkService.retweetPost(post.id)
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { [weak self] completion in
                    if case .failure(let error) = completion {
                        print("Failed to retweet post: \(error)")
                        // Revert optimistic update
                        if let strongSelf = self, index < strongSelf.posts.count {
                            strongSelf.posts[index].isRetweeted = originalRetweetStatus
                            strongSelf.posts[index].retweetsCount = originalRetweetCount
                        }
                    }
                },
                receiveValue: { _ in }
            )
            .store(in: &cancellables)
    }
}

// MARK: - Feed Item Views

class TextFeedItemView: UIView, FeedItemViewProtocol {
    static let reuseIdentifier = "TextFeedItemView"
    
    private let userInfoView = UserInfoView()
    private let contentLabel = UILabel()
    private let actionsView = PostActionsView()
    private let timestampLabel = UILabel()
    
    weak var delegate: PostActionsDelegate?
    private var post: Post?
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }
    
    private func setupUI() {
        backgroundColor = .systemBackground
        
        contentLabel.numberOfLines = 0
        contentLabel.font = .systemFont(ofSize: 16)
        contentLabel.textColor = .label
        
        timestampLabel.font = .systemFont(ofSize: 12)
        timestampLabel.textColor = .secondaryLabel
        
        [userInfoView, contentLabel, timestampLabel, actionsView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }
        
        NSLayoutConstraint.activate([
            userInfoView.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            userInfoView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            userInfoView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            
            contentLabel.topAnchor.constraint(equalTo: userInfoView.bottomAnchor, constant: 8),
            contentLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            contentLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            
            timestampLabel.topAnchor.constraint(equalTo: contentLabel.bottomAnchor, constant: 8),
            timestampLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            
            actionsView.topAnchor.constraint(equalTo: timestampLabel.bottomAnchor, constant: 8),
            actionsView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            actionsView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            actionsView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12)
        ])
        
        actionsView.delegate = self
    }
    
    func configure(with post: Post) {
        self.post = post
        userInfoView.configure(with: post.user)
        contentLabel.text = post.content
        timestampLabel.text = formatTimestamp(post.timestamp)
        actionsView.configure(with: post)
    }
    
    private func formatTimestamp(_ timestamp: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: timestamp, relativeTo: Date())
    }
}

extension TextFeedItemView: PostActionsDelegate {
    func didTapLike() {
        delegate?.didTapLike()
    }
    
    func didTapRetweet() {
        delegate?.didTapRetweet()
    }
    
    func didTapComment() {
        delegate?.didTapComment()
    }
    
    func didTapShare() {
        delegate?.didTapShare()
    }
}

class ImageFeedItemView: UIView, FeedItemViewProtocol {
    static let reuseIdentifier = "ImageFeedItemView"
    
    private let userInfoView = UserInfoView()
    private let contentLabel = UILabel()
    private let mediaImageView = UIImageView()
    private let actionsView = PostActionsView()
    private let timestampLabel = UILabel()
    
    weak var delegate: PostActionsDelegate?
    private var post: Post?
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }
    
    private func setupUI() {
        backgroundColor = .systemBackground
        
        contentLabel.numberOfLines = 0
        contentLabel.font = .systemFont(ofSize: 16)
        contentLabel.textColor = .label
        
        mediaImageView.contentMode = .scaleAspectFill
        mediaImageView.clipsToBounds = true
        mediaImageView.layer.cornerRadius = 12
        mediaImageView.backgroundColor = .systemGray5
        
        timestampLabel.font = .systemFont(ofSize: 12)
        timestampLabel.textColor = .secondaryLabel
        
        [userInfoView, contentLabel, mediaImageView, timestampLabel, actionsView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }
        
        NSLayoutConstraint.activate([
            userInfoView.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            userInfoView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            userInfoView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            
            contentLabel.topAnchor.constraint(equalTo: userInfoView.bottomAnchor, constant: 8),
            contentLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            contentLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            
            mediaImageView.topAnchor.constraint(equalTo: contentLabel.bottomAnchor, constant: 8),
            mediaImageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            mediaImageView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            mediaImageView.heightAnchor.constraint(equalToConstant: 200),
            
            timestampLabel.topAnchor.constraint(equalTo: mediaImageView.bottomAnchor, constant: 8),
            timestampLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            
            actionsView.topAnchor.constraint(equalTo: timestampLabel.bottomAnchor, constant: 8),
            actionsView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            actionsView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            actionsView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12)
        ])
        
        actionsView.delegate = self
    }
    
    func configure(with post: Post) {
        self.post = post
        userInfoView.configure(with: post.user)
        contentLabel.text = post.content
        timestampLabel.text = formatTimestamp(post.timestamp)
        actionsView.configure(with: post)
        
        // Show placeholder for image
        mediaImageView.image = UIImage(systemName: "photo.fill")
        mediaImageView.tintColor = .systemGray3
    }
    
    private func formatTimestamp(_ timestamp: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: timestamp, relativeTo: Date())
    }
}

extension ImageFeedItemView: PostActionsDelegate {
    func didTapLike() {
        delegate?.didTapLike()
    }
    
    func didTapRetweet() {
        delegate?.didTapRetweet()
    }
    
    func didTapComment() {
        delegate?.didTapComment()
    }
    
    func didTapShare() {
        delegate?.didTapShare()
    }
}

class VideoFeedItemView: UIView, FeedItemViewProtocol {
    static let reuseIdentifier = "VideoFeedItemView"
    
    private let userInfoView = UserInfoView()
    private let contentLabel = UILabel()
    private let videoPreviewView = UIView()
    private let playButton = UIButton()
    private let actionsView = PostActionsView()
    private let timestampLabel = UILabel()
    
    weak var delegate: PostActionsDelegate?
    private var post: Post?
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }
    
    private func setupUI() {
        backgroundColor = .systemBackground
        
        contentLabel.numberOfLines = 0
        contentLabel.font = .systemFont(ofSize: 16)
        contentLabel.textColor = .label
        
        videoPreviewView.backgroundColor = .black
        videoPreviewView.layer.cornerRadius = 12
        
        playButton.setImage(UIImage(systemName: "play.circle.fill"), for: .normal)
        playButton.tintColor = .white
        playButton.transform = CGAffineTransform(scaleX: 2, y: 2)
        
        timestampLabel.font = .systemFont(ofSize: 12)
        timestampLabel.textColor = .secondaryLabel
        
        [userInfoView, contentLabel, videoPreviewView, playButton, timestampLabel, actionsView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }
        
        NSLayoutConstraint.activate([
            userInfoView.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            userInfoView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            userInfoView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            
            contentLabel.topAnchor.constraint(equalTo: userInfoView.bottomAnchor, constant: 8),
            contentLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            contentLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            
            videoPreviewView.topAnchor.constraint(equalTo: contentLabel.bottomAnchor, constant: 8),
            videoPreviewView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            videoPreviewView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            videoPreviewView.heightAnchor.constraint(equalToConstant: 200),
            
            playButton.centerXAnchor.constraint(equalTo: videoPreviewView.centerXAnchor),
            playButton.centerYAnchor.constraint(equalTo: videoPreviewView.centerYAnchor),
            
            timestampLabel.topAnchor.constraint(equalTo: videoPreviewView.bottomAnchor, constant: 8),
            timestampLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            
            actionsView.topAnchor.constraint(equalTo: timestampLabel.bottomAnchor, constant: 8),
            actionsView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            actionsView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            actionsView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12)
        ])
        
        actionsView.delegate = self
    }
    
    func configure(with post: Post) {
        self.post = post
        userInfoView.configure(with: post.user)
        contentLabel.text = post.content
        timestampLabel.text = formatTimestamp(post.timestamp)
        actionsView.configure(with: post)
    }
    
    private func formatTimestamp(_ timestamp: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: timestamp, relativeTo: Date())
    }
}

extension VideoFeedItemView: PostActionsDelegate {
    func didTapLike() {
        delegate?.didTapLike()
    }
    
    func didTapRetweet() {
        delegate?.didTapRetweet()
    }
    
    func didTapComment() {
        delegate?.didTapComment()
    }
    
    func didTapShare() {
        delegate?.didTapShare()
    }
}

// MARK: - Supporting Views

class UserInfoView: UIView {
    private let avatarImageView = UIImageView()
    private let nameLabel = UILabel()
    private let usernameLabel = UILabel()
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }
    
    private func setupUI() {
        avatarImageView.backgroundColor = .systemGray4
        avatarImageView.layer.cornerRadius = 20
        avatarImageView.clipsToBounds = true
        avatarImageView.image = UIImage(systemName: "person.circle.fill")
        avatarImageView.tintColor = .systemGray2
        
        nameLabel.font = .boldSystemFont(ofSize: 16)
        nameLabel.textColor = .label
        
        usernameLabel.font = .systemFont(ofSize: 14)
        usernameLabel.textColor = .secondaryLabel
        
        [avatarImageView, nameLabel, usernameLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }
        
        NSLayoutConstraint.activate([
            avatarImageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            avatarImageView.topAnchor.constraint(equalTo: topAnchor),
            avatarImageView.widthAnchor.constraint(equalToConstant: 40),
            avatarImageView.heightAnchor.constraint(equalToConstant: 40),
            
            nameLabel.leadingAnchor.constraint(equalTo: avatarImageView.trailingAnchor, constant: 12),
            nameLabel.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            nameLabel.trailingAnchor.constraint(equalTo: trailingAnchor),
            
            usernameLabel.leadingAnchor.constraint(equalTo: avatarImageView.trailingAnchor, constant: 12),
            usernameLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 2),
            usernameLabel.trailingAnchor.constraint(equalTo: trailingAnchor),
            usernameLabel.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }
    
    func configure(with user: User) {
        nameLabel.text = user.displayName
        usernameLabel.text = "@\(user.username)"
    }
}

protocol PostActionsDelegate: AnyObject {
    func didTapLike()
    func didTapRetweet()
    func didTapComment()
    func didTapShare()
}

class PostActionsView: UIView {
    private let likeButton = UIButton()
    private let retweetButton = UIButton()
    private let commentButton = UIButton()
    private let shareButton = UIButton()
    
    weak var delegate: PostActionsDelegate?
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }
    
    private func setupUI() {
        let buttons = [commentButton, retweetButton, likeButton, shareButton]
        let icons = ["bubble.left", "arrow.2.squarepath", "heart", "square.and.arrow.up"]
        
        for (button, icon) in zip(buttons, icons) {
            button.setImage(UIImage(systemName: icon), for: .normal)
            button.tintColor = .secondaryLabel
            button.titleLabel?.font = .systemFont(ofSize: 14)
            button.setTitleColor(.secondaryLabel, for: .normal)
            button.translatesAutoresizingMaskIntoConstraints = false
            addSubview(button)
        }
        
        commentButton.addTarget(self, action: #selector(commentTapped), for: .touchUpInside)
        retweetButton.addTarget(self, action: #selector(retweetTapped), for: .touchUpInside)
        likeButton.addTarget(self, action: #selector(likeTapped), for: .touchUpInside)
        shareButton.addTarget(self, action: #selector(shareTapped), for: .touchUpInside)
        
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 40),
            
            commentButton.leadingAnchor.constraint(equalTo: leadingAnchor),
            commentButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            
            retweetButton.leadingAnchor.constraint(equalTo: commentButton.trailingAnchor, constant: 60),
            retweetButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            
            likeButton.leadingAnchor.constraint(equalTo: retweetButton.trailingAnchor, constant: 60),
            likeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            
            shareButton.leadingAnchor.constraint(equalTo: likeButton.trailingAnchor, constant: 60),
            shareButton.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }
    
    func configure(with post: Post) {
        commentButton.setTitle(post.commentsCount > 0 ? "\(post.commentsCount)" : "", for: .normal)
        retweetButton.setTitle(post.retweetsCount > 0 ? "\(post.retweetsCount)" : "", for: .normal)
        likeButton.setTitle(post.likesCount > 0 ? "\(post.likesCount)" : "", for: .normal)
        
        likeButton.setImage(UIImage(systemName: post.isLiked ? "heart.fill" : "heart"), for: .normal)
        likeButton.tintColor = post.isLiked ? .systemRed : .secondaryLabel
        likeButton.setTitleColor(post.isLiked ? .systemRed : .secondaryLabel, for: .normal)
        
        retweetButton.setImage(UIImage(systemName: "arrow.2.squarepath"), for: .normal)
        retweetButton.tintColor = post.isRetweeted ? .systemGreen : .secondaryLabel
        retweetButton.setTitleColor(post.isRetweeted ? .systemGreen : .secondaryLabel, for: .normal)
    }
    
    @objc private func commentTapped() {
        delegate?.didTapComment()
    }
    
    @objc private func retweetTapped() {
        delegate?.didTapRetweet()
    }
    
    @objc private func likeTapped() {
        delegate?.didTapLike()
    }
    
    @objc private func shareTapped() {
        delegate?.didTapShare()
    }
}

// MARK: - Feed Item Factory (Plugin System)
class FeedItemFactory {
    static func createFeedItemView(for post: Post) -> FeedItemViewProtocol {
        switch post.type {
        case .text:
            return TextFeedItemView()
        case .image:
            return ImageFeedItemView()
        case .video:
            return VideoFeedItemView()
        }
    }
}

// MARK: - Feed Cell
class FeedTableViewCell: UITableViewCell {
    static let reuseIdentifier = "FeedTableViewCell"
    
    private var feedItemView: FeedItemViewProtocol?
    weak var delegate: PostActionsDelegate?
    private var postIndex: Int = 0
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }
    
    private func setupUI() {
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear
    }
    
    func configure(with post: Post, index: Int) {
        self.postIndex = index
        
        // Remove existing feed item view
        feedItemView?.removeFromSuperview()
        
        // Create new feed item view
        feedItemView = FeedItemFactory.createFeedItemView(for: post)
        
        guard let feedItemView = feedItemView else { return }
        
        // Configure feed item view
        feedItemView.configure(with: post)
        
        // Set up delegate if the view supports it
        if let textView = feedItemView as? TextFeedItemView {
            textView.delegate = self
        } else if let imageView = feedItemView as? ImageFeedItemView {
            imageView.delegate = self
        } else if let videoView = feedItemView as? VideoFeedItemView {
            videoView.delegate = self
        }
        
        // Add to content view
        feedItemView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(feedItemView)
        
        NSLayoutConstraint.activate([
            feedItemView.topAnchor.constraint(equalTo: contentView.topAnchor),
            feedItemView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            feedItemView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            feedItemView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8)
        ])
    }
    
    override func prepareForReuse() {
        super.prepareForReuse()
        feedItemView?.removeFromSuperview()
        feedItemView = nil
    }
}

extension FeedTableViewCell: PostActionsDelegate {
    func didTapLike() {
        delegate?.didTapLike()
    }
    
    func didTapRetweet() {
        delegate?.didTapRetweet()
    }
    
    func didTapComment() {
        delegate?.didTapComment()
    }
    
    func didTapShare() {
        delegate?.didTapShare()
    }
}

// MARK: - Main Feed View Controller
class FeedViewController: UIViewController {
    private let tableView = UITableView()
    private let refreshControl = UIRefreshControl()
    private let loadingIndicator = UIActivityIndicatorView(style: .medium)
    private let viewModel = FeedViewModel()
    private var cancellables = Set<AnyCancellable>()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        bindViewModel()
        viewModel.loadInitialPosts()
    }
    
    private func setupUI() {
        title = "Social Feed"
        view.backgroundColor = .systemBackground
        navigationController?.navigationBar.prefersLargeTitles = true
        
        // Setup table view
        tableView.delegate = self
        tableView.dataSource = self
        tableView.backgroundColor = .systemBackground
        tableView.separatorStyle = .none
        tableView.estimatedRowHeight = 200
        tableView.rowHeight = UITableView.automaticDimension
        tableView.register(FeedTableViewCell.self, forCellReuseIdentifier: FeedTableViewCell.reuseIdentifier)
        
        // Setup refresh control
        refreshControl.addTarget(self, action: #selector(refreshTapped), for: .valueChanged)
        tableView.refreshControl = refreshControl
        
        // Setup loading indicator
        loadingIndicator.hidesWhenStopped = true
        
        // Layout
        tableView.translatesAutoresizingMaskIntoConstraints = false
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
        
        view.addSubview(tableView)
        view.addSubview(loadingIndicator)
        
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            loadingIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }
    
    private func bindViewModel() {
        // Bind posts
        viewModel.$posts
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.tableView.reloadData()
            }
            .store(in: &cancellables)
        
        // Bind loading state
        viewModel.$isLoading
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isLoading in
                if isLoading && self?.viewModel.posts.isEmpty == true {
                    self?.loadingIndicator.startAnimating()
                } else {
                    self?.loadingIndicator.stopAnimating()
                }
            }
            .store(in: &cancellables)
        
        // Bind refreshing state
        viewModel.$isRefreshing
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isRefreshing in
                if !isRefreshing {
                    self?.refreshControl.endRefreshing()
                }
            }
            .store(in: &cancellables)
        
        // Bind error
        viewModel.$error
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] error in
                self?.showError(error)
            }
            .store(in: &cancellables)
    }
    
    @objc private func refreshTapped() {
        viewModel.refreshPosts()
    }
    
    private func showError(_ message: String) {
        let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

// MARK: - TableView DataSource & Delegate
extension FeedViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return viewModel.posts.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: FeedTableViewCell.reuseIdentifier, for: indexPath) as! FeedTableViewCell
        let post = viewModel.posts[indexPath.row]
        cell.configure(with: post, index: indexPath.row)
        cell.delegate = PostActionsCellDelegate(viewModel: viewModel, index: indexPath.row)
        return cell
    }
    
    func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        // Load more posts when near the end
        if indexPath.row >= viewModel.posts.count - 3 {
            viewModel.loadMorePosts()
        }
    }
}

// MARK: - Post Actions Cell Delegate
class PostActionsCellDelegate: PostActionsDelegate {
    private let viewModel: FeedViewModel
    private let index: Int
    
    init(viewModel: FeedViewModel, index: Int) {
        self.viewModel = viewModel
        self.index = index
    }
    
    func didTapLike() {
        viewModel.likePost(at: index)
    }
    
    func didTapRetweet() {
        viewModel.retweetPost(at: index)
    }
    
    func didTapComment() {
        print("Comment tapped for post at index \(index)")
    }
    
    func didTapShare() {
        print("Share tapped for post at index \(index)")
    }
}

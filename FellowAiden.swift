import Foundation

// MARK: - Errors

enum FellowAidenError: LocalizedError {
    case invalidCredentials
    case networkError(String)
    case validationError(String)
    case missingData(String)
    case decodingError(String)

    var errorDescription: String? {
        switch self {
        case .invalidCredentials:
            return "Email or password incorrect"
        case .networkError(let message):
            return "Network error: \(message)"
        case .validationError(let message):
            return "Validation error: \(message)"
        case .missingData(let message):
            return "Missing data: \(message)"
        case .decodingError(let message):
            return "Decoding error: \(message)"
        }
    }
}

// MARK: - Data Models

struct CoffeeProfile: Codable {
    var id: String?
    var profileType: Int
    var title: String
    var ratio: Double
    var bloomEnabled: Bool
    var bloomRatio: Double
    var bloomDuration: Int
    var bloomTemperature: Double
    var ssPulsesEnabled: Bool
    var ssPulsesNumber: Int
    var ssPulsesInterval: Int
    var ssPulseTemperatures: [Double]
    var batchPulsesEnabled: Bool
    var batchPulsesNumber: Int
    var batchPulsesInterval: Int
    var batchPulseTemperatures: [Double]

    // Server-side fields (optional, not for creation)
    var createdAt: String?
    var deletedAt: String?
    var lastUsedTime: String?
    var sharedFrom: String?
    var isDefaultProfile: Bool?
    var instantBrew: Bool?
    var folder: String?
    var duration: Int?
    var lastGBQuantity: Int?

    func validate() throws {
        // Title validation
        if title.count > 50 {
            throw FellowAidenError.validationError("title must be <= 50 characters")
        }
        let titleRegex = "^[A-Za-z0-9 !@#$%&*\\-+?/.,:)(]+$"
        if title.range(of: titleRegex, options: .regularExpression) == nil {
            throw FellowAidenError.validationError("title contains invalid characters")
        }

        // Ratio validation (14-20 with 0.5 increments)
        let ratioEnum = stride(from: 14.0, through: 20.0, by: 0.5)
        if !ratioEnum.contains(ratio) {
            throw FellowAidenError.validationError("ratio must be between 14 and 20 with 0.5 increments")
        }

        // Bloom ratio validation (1-3 with 0.5 increments)
        let bloomRatioEnum = stride(from: 1.0, through: 3.0, by: 0.5)
        if !bloomRatioEnum.contains(bloomRatio) {
            throw FellowAidenError.validationError("bloomRatio must be between 1 and 3 with 0.5 increments")
        }

        // Bloom duration validation (1-120)
        if bloomDuration < 1 || bloomDuration > 120 {
            throw FellowAidenError.validationError("bloomDuration must be between 1 and 120")
        }

        // Temperature validation (50-99 with 0.5 increments)
        let tempEnum = stride(from: 50.0, through: 99.0, by: 0.5)
        if !tempEnum.contains(bloomTemperature) {
            throw FellowAidenError.validationError("bloomTemperature must be between 50 and 99 with 0.5 increments")
        }

        // Pulses number validation (1-10)
        if ssPulsesNumber < 1 || ssPulsesNumber > 10 {
            throw FellowAidenError.validationError("ssPulsesNumber must be between 1 and 10")
        }
        if batchPulsesNumber < 1 || batchPulsesNumber > 10 {
            throw FellowAidenError.validationError("batchPulsesNumber must be between 1 and 10")
        }

        // Pulses interval validation (5-60)
        if ssPulsesInterval < 5 || ssPulsesInterval > 60 {
            throw FellowAidenError.validationError("ssPulsesInterval must be between 5 and 60")
        }
        if batchPulsesInterval < 5 || batchPulsesInterval > 60 {
            throw FellowAidenError.validationError("batchPulsesInterval must be between 5 and 60")
        }

        // Pulse temperatures validation
        for temp in ssPulseTemperatures {
            if !tempEnum.contains(temp) {
                throw FellowAidenError.validationError("ssPulseTemperature must be between 50 and 99")
            }
        }
        for temp in batchPulseTemperatures {
            if !tempEnum.contains(temp) {
                throw FellowAidenError.validationError("batchPulseTemperature must be between 50 and 99")
            }
        }
    }

    mutating func removeServerFields() {
        id = nil
        createdAt = nil
        deletedAt = nil
        lastUsedTime = nil
        sharedFrom = nil
        isDefaultProfile = nil
        instantBrew = nil
        folder = nil
        duration = nil
        lastGBQuantity = nil
    }
}

struct CoffeeSchedule: Codable {
    var id: String?
    var days: [Bool] // 7 booleans (Sunday-Saturday)
    var secondFromStartOfTheDay: Int // 0-86399
    var enabled: Bool
    var amountOfWater: Int // 150-1500 ml
    var profileId: String // Format: p{digits} or plocal{digits}

    func validate() throws {
        if days.count != 7 {
            throw FellowAidenError.validationError("days must have exactly 7 elements")
        }

        if secondFromStartOfTheDay < 0 || secondFromStartOfTheDay > 86399 {
            throw FellowAidenError.validationError("secondFromStartOfTheDay must be between 0 and 86399")
        }

        if amountOfWater < 150 || amountOfWater > 1500 {
            throw FellowAidenError.validationError("amountOfWater must be between 150 and 1500")
        }

        let profileIdRegex = "^(p|plocal)\\d+$"
        if profileId.range(of: profileIdRegex, options: .regularExpression) == nil {
            throw FellowAidenError.validationError("profileId must match format: p{digits} or plocal{digits}")
        }
    }
}

struct DeviceConfig: Codable {
    let id: String
    let displayName: String?
    // Add other fields as needed based on your use case
}

// MARK: - API Response Models

struct AuthResponse: Codable {
    let accessToken: String
    let refreshToken: String
}

struct ShareLinkResponse: Codable {
    let link: String
}

// MARK: - FellowAiden Client

class FellowAiden {
    // MARK: - Constants

    private let baseURL = "https://l8qtmnc692.execute-api.us-west-2.amazonaws.com/v1"
    private let userAgent = "Fellow/2 CFNetwork/3860.200.71 Darwin/25.1.0"

    // MARK: - Properties

    private let email: String
    private let password: String
    private var accessToken: String?
    private var refreshToken: String?
    private var deviceId: String?

    private let session: URLSession

    // MARK: - Cache

    private var cachedProfiles: [CoffeeProfile]?
    private var cachedSchedules: [CoffeeSchedule]?
    private var cachedDeviceConfig: DeviceConfig?

    // MARK: - Initialization

    init(email: String, password: String) {
        self.email = email
        self.password = password

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        self.session = URLSession(configuration: config)
    }

    // MARK: - Authentication

    func authenticate() async throws {
        let endpoint = "/auth/login"
        let url = URL(string: baseURL + endpoint)!

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")

        let body: [String: String] = [
            "email": email,
            "password": password
        ]
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw FellowAidenError.networkError("Invalid response")
        }

        guard httpResponse.statusCode == 200 else {
            throw FellowAidenError.invalidCredentials
        }

        let authResponse = try JSONDecoder().decode(AuthResponse.self, from: data)
        self.accessToken = authResponse.accessToken
        self.refreshToken = authResponse.refreshToken

        // Fetch device after authentication
        try await fetchDevice()
    }

    func refreshAccessToken() async throws {
        guard let refreshToken = refreshToken else {
            throw FellowAidenError.missingData("Refresh token not available")
        }

        guard let accessToken = accessToken else {
            throw FellowAidenError.missingData("Access token not available")
        }

        let endpoint = "/auth/refresh-token"
        let url = URL(string: baseURL + endpoint)!

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

        let body: [String: String] = ["refreshToken": refreshToken]
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw FellowAidenError.networkError("Invalid response")
        }

        guard httpResponse.statusCode == 201 else {
            throw FellowAidenError.networkError("Token refresh failed with status \(httpResponse.statusCode)")
        }

        struct RefreshResponse: Codable {
            let accessToken: String
        }

        let refreshResponse = try JSONDecoder().decode(RefreshResponse.self, from: data)
        self.accessToken = refreshResponse.accessToken
    }

    // MARK: - Device Management

    private func fetchDevice() async throws {
        let endpoint = "/devices"
        let url = URL(string: baseURL + endpoint + "?dataType=real")!

        let data = try await makeAuthenticatedRequest(url: url, method: "GET")

        let devices = try JSONDecoder().decode([DeviceConfig].self, from: data)
        guard let device = devices.first else {
            throw FellowAidenError.missingData("No device found")
        }

        self.deviceId = device.id
        self.cachedDeviceConfig = device

        // Reset cached data when device changes
        self.cachedProfiles = nil
        self.cachedSchedules = nil
    }

    func getDeviceConfig(remote: Bool = false) async throws -> DeviceConfig {
        if remote || cachedDeviceConfig == nil {
            try await fetchDevice()
        }

        guard let config = cachedDeviceConfig else {
            throw FellowAidenError.missingData("Device config not available")
        }

        return config
    }

    func getDisplayName() -> String? {
        return cachedDeviceConfig?.displayName
    }

    func getDeviceId() -> String? {
        return deviceId
    }

    // MARK: - Profile Management

    func getProfiles(refresh: Bool = false) async throws -> [CoffeeProfile] {
        if !refresh, let cached = cachedProfiles {
            return cached
        }

        guard let deviceId = deviceId else {
            throw FellowAidenError.missingData("Device ID not available")
        }

        let endpoint = "/devices/\(deviceId)/profiles"
        let url = URL(string: baseURL + endpoint)!

        let data = try await makeAuthenticatedRequest(url: url, method: "GET")

        let profiles = try JSONDecoder().decode([CoffeeProfile].self, from: data)
        self.cachedProfiles = profiles

        return profiles
    }

    func getProfileByTitle(_ title: String, fuzzy: Bool = false) async throws -> CoffeeProfile? {
        let profiles = try await getProfiles()

        if fuzzy {
            // Simple fuzzy matching
            return profiles.first { profile in
                similarity(profile.title.lowercased(), title.lowercased()) > 0.65
            }
        } else {
            return profiles.first { $0.title.lowercased() == title.lowercased() }
        }
    }

    func createProfile(_ profile: CoffeeProfile) async throws -> CoffeeProfile {
        var mutableProfile = profile

        // Validate profile
        try mutableProfile.validate()

        // Ensure no server-side fields
        if mutableProfile.id != nil {
            throw FellowAidenError.validationError("Candidate profiles must not have an 'id' field")
        }

        guard let deviceId = deviceId else {
            throw FellowAidenError.missingData("Device ID not available")
        }

        let endpoint = "/devices/\(deviceId)/profiles"
        let url = URL(string: baseURL + endpoint)!

        let data = try await makeAuthenticatedRequest(url: url, method: "POST", body: mutableProfile)

        let createdProfile = try JSONDecoder().decode(CoffeeProfile.self, from: data)

        // Refresh cached profiles
        try await fetchDevice()

        return createdProfile
    }

    func updateProfile(id: String, profile: CoffeeProfile) async throws {
        var mutableProfile = profile

        // Validate profile
        try mutableProfile.validate()

        // Remove server-side fields
        mutableProfile.removeServerFields()

        guard let deviceId = deviceId else {
            throw FellowAidenError.missingData("Device ID not available")
        }

        let endpoint = "/devices/\(deviceId)/profiles/\(id)"
        let url = URL(string: baseURL + endpoint)!

        _ = try await makeAuthenticatedRequest(url: url, method: "PATCH", body: mutableProfile)

        // Refresh cached profiles
        try await fetchDevice()
    }

    func deleteProfile(id: String) async throws {
        guard let deviceId = deviceId else {
            throw FellowAidenError.missingData("Device ID not available")
        }

        let endpoint = "/devices/\(deviceId)/profiles/\(id)"
        let url = URL(string: baseURL + endpoint)!

        _ = try await makeAuthenticatedRequest(url: url, method: "DELETE")

        // Refresh cached profiles
        try await fetchDevice()
    }

    func generateShareLink(profileId: String) async throws -> String {
        guard let deviceId = deviceId else {
            throw FellowAidenError.missingData("Device ID not available")
        }

        let endpoint = "/devices/\(deviceId)/profiles/\(profileId)/share"
        let url = URL(string: baseURL + endpoint)!

        let data = try await makeAuthenticatedRequest(url: url, method: "POST")

        let response = try JSONDecoder().decode(ShareLinkResponse.self, from: data)
        return response.link
    }

    func parseBrewLink(_ link: String) async throws -> CoffeeProfile {
        // Extract brew ID from URL
        let pattern = "(?:.*?/p/)?([a-zA-Z0-9]+)/?$"
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: link, range: NSRange(link.startIndex..., in: link)),
              let brewIdRange = Range(match.range(at: 1), in: link) else {
            throw FellowAidenError.validationError("Invalid profile URL or ID format")
        }

        let brewId = String(link[brewIdRange])

        let endpoint = "/shared/\(brewId)"
        let url = URL(string: baseURL + endpoint)!

        let data = try await makeAuthenticatedRequest(url: url, method: "GET")

        var profile = try JSONDecoder().decode(CoffeeProfile.self, from: data)
        profile.removeServerFields()

        return profile
    }

    func createProfileFromLink(_ link: String) async throws -> CoffeeProfile {
        let profile = try await parseBrewLink(link)
        return try await createProfile(profile)
    }

    // MARK: - Schedule Management

    func getSchedules(refresh: Bool = false) async throws -> [CoffeeSchedule] {
        if !refresh, let cached = cachedSchedules {
            return cached
        }

        guard let deviceId = deviceId else {
            throw FellowAidenError.missingData("Device ID not available")
        }

        let endpoint = "/devices/\(deviceId)/schedules"
        let url = URL(string: baseURL + endpoint)!

        let data = try await makeAuthenticatedRequest(url: url, method: "GET")

        let schedules = try JSONDecoder().decode([CoffeeSchedule].self, from: data)
        self.cachedSchedules = schedules

        return schedules
    }

    func createSchedule(_ schedule: CoffeeSchedule) async throws -> CoffeeSchedule {
        var mutableSchedule = schedule

        // Validate schedule
        try mutableSchedule.validate()

        // Ensure no server-side fields
        if mutableSchedule.id != nil {
            throw FellowAidenError.validationError("Candidate schedules must not have an 'id' field")
        }

        guard let deviceId = deviceId else {
            throw FellowAidenError.missingData("Device ID not available")
        }

        let endpoint = "/devices/\(deviceId)/schedules"
        let url = URL(string: baseURL + endpoint)!

        let data = try await makeAuthenticatedRequest(url: url, method: "POST", body: mutableSchedule)

        let createdSchedule = try JSONDecoder().decode(CoffeeSchedule.self, from: data)

        // Refresh cached schedules
        try await fetchDevice()

        return createdSchedule
    }

    func deleteSchedule(id: String) async throws {
        guard let deviceId = deviceId else {
            throw FellowAidenError.missingData("Device ID not available")
        }

        let endpoint = "/devices/\(deviceId)/schedules/\(id)"
        let url = URL(string: baseURL + endpoint)!

        _ = try await makeAuthenticatedRequest(url: url, method: "DELETE")

        // Refresh cached schedules
        try await fetchDevice()
    }

    func toggleSchedule(id: String, enabled: Bool) async throws {
        guard let deviceId = deviceId else {
            throw FellowAidenError.missingData("Device ID not available")
        }

        let endpoint = "/devices/\(deviceId)/schedules/\(id)"
        let url = URL(string: baseURL + endpoint)!

        let body = ["enabled": enabled]
        _ = try await makeAuthenticatedRequest(url: url, method: "PATCH", body: body)

        // Refresh cached schedules
        try await fetchDevice()
    }

    func adjustSetting(setting: String, value: Any) async throws {
        guard let deviceId = deviceId else {
            throw FellowAidenError.missingData("Device ID not available")
        }

        let endpoint = "/devices/\(deviceId)"
        let url = URL(string: baseURL + endpoint)!

        let body = [setting: value]
        _ = try await makeAuthenticatedRequest(url: url, method: "PATCH", body: body)

        // Refresh device config
        try await fetchDevice()
    }

    // MARK: - Network Helper with Auto-Refresh

    private func makeAuthenticatedRequest<T: Encodable>(
        url: URL,
        method: String,
        body: T? = nil as String?,
        retryCount: Int = 0
    ) async throws -> Data {
        guard let accessToken = accessToken else {
            throw FellowAidenError.missingData("Access token not available. Call authenticate() first.")
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

        if let body = body {
            request.httpBody = try JSONEncoder().encode(body)
        }

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw FellowAidenError.networkError("Invalid response")
        }

        // Handle 401 with automatic token refresh
        if httpResponse.statusCode == 401 && retryCount < 1 {
            // Try to refresh token
            do {
                try await refreshAccessToken()
                // Retry the request with new token
                return try await makeAuthenticatedRequest(url: url, method: method, body: body, retryCount: retryCount + 1)
            } catch {
                // If refresh fails, try full re-authentication
                try await authenticate()
                return try await makeAuthenticatedRequest(url: url, method: method, body: body, retryCount: retryCount + 1)
            }
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw FellowAidenError.networkError("HTTP \(httpResponse.statusCode): \(errorMessage)")
        }

        return data
    }

    // MARK: - Utilities

    private func similarity(_ a: String, _ b: String) -> Double {
        let longer = a.count > b.count ? a : b
        let shorter = a.count > b.count ? b : a

        if longer.isEmpty {
            return 1.0
        }

        let editDistance = levenshteinDistance(shorter, longer)
        return (Double(longer.count) - Double(editDistance)) / Double(longer.count)
    }

    private func levenshteinDistance(_ s1: String, _ s2: String) -> Int {
        let s1 = Array(s1)
        let s2 = Array(s2)
        var dist = [[Int]](repeating: [Int](repeating: 0, count: s2.count + 1), count: s1.count + 1)

        for i in 0...s1.count {
            dist[i][0] = i
        }

        for j in 0...s2.count {
            dist[0][j] = j
        }

        for i in 1...s1.count {
            for j in 1...s2.count {
                if s1[i-1] == s2[j-1] {
                    dist[i][j] = dist[i-1][j-1]
                } else {
                    dist[i][j] = min(
                        dist[i-1][j] + 1,
                        dist[i][j-1] + 1,
                        dist[i-1][j-1] + 1
                    )
                }
            }
        }

        return dist[s1.count][s2.count]
    }
}

// MARK: - Usage Example

/*

 // Initialize client
 let aiden = FellowAiden(email: "your-email@example.com", password: "your-password")

 // Authenticate
 try await aiden.authenticate()

 // Get profiles
 let profiles = try await aiden.getProfiles()
 print("Found \(profiles.count) profiles")

 // Create a new profile
 let newProfile = CoffeeProfile(
     id: nil,
     profileType: 0,
     title: "My Test Profile",
     ratio: 16.0,
     bloomEnabled: true,
     bloomRatio: 2.0,
     bloomDuration: 30,
     bloomTemperature: 93.0,
     ssPulsesEnabled: true,
     ssPulsesNumber: 4,
     ssPulsesInterval: 30,
     ssPulseTemperatures: [93.0, 92.0, 91.0, 90.0],
     batchPulsesEnabled: true,
     batchPulsesNumber: 4,
     batchPulsesInterval: 30,
     batchPulseTemperatures: [93.0, 92.0, 91.0, 90.0]
 )

 let created = try await aiden.createProfile(newProfile)
 print("Created profile with ID: \(created.id ?? "unknown")")

 // Update profile
 var updatedProfile = created
 updatedProfile.title = "Updated Profile"
 updatedProfile.ratio = 17.0
 try await aiden.updateProfile(id: created.id!, profile: updatedProfile)

 // Generate share link
 let shareLink = try await aiden.generateShareLink(profileId: created.id!)
 print("Share link: \(shareLink)")

 // Delete profile
 try await aiden.deleteProfile(id: created.id!)

 // Token refresh happens automatically on 401 responses

 */

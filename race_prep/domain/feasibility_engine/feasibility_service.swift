import Foundation

protocol FeasibilityServiceProtocol {
    func evaluate(request: FeasibilityRequestDTO) async throws -> FeasibilityResponseDTO
}

final class FeasibilityService: FeasibilityServiceProtocol {
    private let supabase = SupabaseClientProvider.shared.client

    func evaluate(request: FeasibilityRequestDTO) async throws -> FeasibilityResponseDTO {
        let body = try JSONEncoder().encode(request)
        let response = try await supabase.functions.invoke(
            "evaluate_feasibility",
            options: FunctionInvokeOptions(body: body)
        )
        return try JSONDecoder().decode(FeasibilityResponseDTO.self, from: response.data)
    }
}

// MARK: - Mock for testing

final class MockFeasibilityService: FeasibilityServiceProtocol {
    var result: FeasibilityResponseDTO = FeasibilityResponseDTO(
        feasibility_label: "green",
        explanation_text: "This is a realistic goal.",
        weeks_available: 16,
        weeks_recommended_minimum: 8,
        vdot_estimate: 43,
        predicted_finish_seconds: 1500,
        gap_seconds: 0,
        risk_factors: [],
        suggested_alternatives: []
    )

    func evaluate(request: FeasibilityRequestDTO) async throws -> FeasibilityResponseDTO { result }
}

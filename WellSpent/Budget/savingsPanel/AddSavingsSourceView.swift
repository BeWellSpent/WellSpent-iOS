import SwiftUI
import WellSpentAPI
import WellSpentREST

struct AddSavingsSourceView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable private var viewModel: AddSavingsSourceViewModel
    private let people: [Wellspent_V1_BudgetPerson]
    private let onDone: (Wellspent_V1_SavingsSource) -> Void

    init(
        budgetProfileID: String,
        currencyCode: String,
        people: [Wellspent_V1_BudgetPerson],
        defaultPersonID: Int64,
        restClient: WellSpentREST.Client,
        onDone: @escaping (Wellspent_V1_SavingsSource) -> Void
    ) {
        _viewModel = Bindable(wrappedValue: AddSavingsSourceViewModel(
            budgetProfileID: budgetProfileID,
            currencyCode: currencyCode,
            defaultPersonID: defaultPersonID,
            restClient: restClient
        ))
        self.people = people
        self.onDone = onDone
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $viewModel.name)
                        .accessibilityIdentifier("addSavingsNameField")

                    AmountTextField(text: $viewModel.amountText)
                        .accessibilityIdentifier("addSavingsAmountField")

                    ColorDotPickerField(
                        title: "Who is saving",
                        selection: $viewModel.budgetPersonID,
                        options: people.map { ColorDotOption(id: $0.id, name: $0.userName, hex: $0.color) },
                        accessibilityIdentifier: "addSavingsPersonPicker"
                    )
                } footer: {
                    Text("Sets the amount in your plan. No transaction is created: whatever you transfer to savings, in as many parts as you like, counts as saved.")
                }

                if let errorMessage = viewModel.errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                            .accessibilityIdentifier("addSavingsErrorMessage")
                    }
                }
            }
            .sheetChrome(Text("Add Savings")) { dismiss() }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task {
                            if let source = await viewModel.submit() {
                                onDone(source)
                                dismiss()
                            }
                        }
                    } label: {
                        if viewModel.isSubmitting {
                            ProgressView()
                        } else {
                            Text("Add")
                        }
                    }
                    .disabled(!viewModel.canSubmit)
                    .accessibilityIdentifier("saveSavingsButton")
                }
            }
        }
    }
}

#Preview {
    AddSavingsSourceView(
        budgetProfileID: "preview-budget",
        currencyCode: "USD",
        people: [.with { $0.id = 1; $0.userName = "Alex" }],
        defaultPersonID: 1,
        restClient: RESTClient.makePublicClient(baseURL: "http://localhost:1")
    ) { _ in }
}

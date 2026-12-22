import SwiftUI
import WellSpentAPI
import WellSpentREST

struct EditSavingsSourceView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable private var viewModel: EditSavingsSourceViewModel
    private let people: [Wellspent_V1_BudgetPerson]
    private let onDone: (Wellspent_V1_SavingsSource) -> Void

    init(
        source: Wellspent_V1_SavingsSource,
        currencyCode: String,
        people: [Wellspent_V1_BudgetPerson],
        restClient: WellSpentREST.Client,
        onDone: @escaping (Wellspent_V1_SavingsSource) -> Void
    ) {
        _viewModel = Bindable(wrappedValue: EditSavingsSourceViewModel(
            source: source,
            currencyCode: currencyCode,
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
                        .accessibilityIdentifier("editSavingsNameField")

                    AmountTextField(text: $viewModel.amountText)
                        .accessibilityIdentifier("editSavingsAmountField")

                    ColorDotPickerField(
                        title: "Who is saving",
                        selection: $viewModel.budgetPersonID,
                        options: people.map { ColorDotOption(id: $0.id, name: $0.userName, hex: $0.color) },
                        noneOption: (id: Int64(0), label: "No one"),
                        accessibilityIdentifier: "editSavingsPersonPicker"
                    )
                } footer: {
                    Text("Sets the amount in your plan. No transaction is created: whatever you transfer to savings, in as many parts as you like, counts as saved.")
                }

                if let errorMessage = viewModel.errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                            .accessibilityIdentifier("editSavingsErrorMessage")
                    }
                }
            }
            .sheetChrome(Text("Edit Savings")) { dismiss() }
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
                            Text("Save")
                        }
                    }
                    .disabled(!viewModel.canSubmit)
                    .accessibilityIdentifier("saveEditedSavingsButton")
                }
            }
        }
    }
}

#Preview {
    EditSavingsSourceView(
        source: .with {
            $0.id = 1
            $0.name = "Emergency Fund"
            $0.amount = .with { $0.units = 300; $0.currency = "USD" }
            $0.budgetPersonID = 1
        },
        currencyCode: "USD",
        people: [.with { $0.id = 1; $0.userName = "Alex" }],
        restClient: RESTClient.makePublicClient(baseURL: "http://localhost:1")
    ) { _ in }
}

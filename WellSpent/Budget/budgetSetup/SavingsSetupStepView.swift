import SwiftUI
import WellSpentAPI
import WellSpentREST

/// The wizard's final step: recurring savings.
///
/// A savings source only plans an amount for a person; it creates no
/// transaction. Reuses `AddSavingsSourceViewModel` with a fresh instance after
/// each add so the form resets, the same pattern `PaymentMethodsSetupStepView`
/// established.
struct SavingsSetupStepView: View {
    let budgetProfileID: String
    let currencyCode: String
    let people: [Wellspent_V1_BudgetPerson]
    let restClient: WellSpentREST.Client
    let onFinish: () -> Void

    @State private var viewModel: AddSavingsSourceViewModel
    @State private var addedSources: [Wellspent_V1_SavingsSource] = []

    init(
        budgetProfileID: String,
        currencyCode: String,
        people: [Wellspent_V1_BudgetPerson],
        restClient: WellSpentREST.Client,
        onFinish: @escaping () -> Void
    ) {
        self.budgetProfileID = budgetProfileID
        self.currencyCode = currencyCode
        self.people = people
        self.restClient = restClient
        self.onFinish = onFinish
        _viewModel = State(initialValue: AddSavingsSourceViewModel(
            budgetProfileID: budgetProfileID,
            currencyCode: currencyCode,
            defaultPersonID: people.first?.id ?? 0,
            restClient: restClient
        ))
    }

    var body: some View {
        SetupStepScaffold(step: .savings) {
            if !addedSources.isEmpty {
                HomeSectionHeader(title: Text("Added so far"))
                SetupAddedList(items: addedSources) { source in
                    HStack(spacing: 12) {
                        Image(systemName: "lock")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.green)
                            .frame(width: 28, height: 28)
                            .background(Color.green.opacity(0.12), in: Circle())
                            .accessibilityHidden(true)
                        SetupRowText(title: source.name, detail: people.first { $0.id == source.budgetPersonID }?.userName ?? "")
                    }
                }
            }

            HomeSectionHeader(title: Text("Add savings"))
            addForm

            if let errorMessage = viewModel.errorMessage {
                InlineErrorBanner(message: errorMessage)
            }
        } action: {
            Button("Finish setup") { onFinish() }
                .buttonStyle(PrimaryActionButtonStyle())
                .accessibilityIdentifier("setupSkipButton")
        }
    }

    private var addForm: some View {
        HomeCard {
            VStack(alignment: .leading, spacing: 14) {
                // Even split, as on Register: a priority on Name squeezed Amount to nothing.
                HStack(alignment: .top, spacing: 10) {
                    LabeledFieldBox(label: Text("Name")) {
                        TextField("e.g. Holiday", text: $viewModel.name)
                            .accessibilityIdentifier("setupSavingsNameField")
                    }
                    LabeledFieldBox(label: Text("Amount")) {
                        AmountTextField(text: $viewModel.amountText)
                            .multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("setupSavingsAmountField")
                    }
                }

                ColorDotPickerField(
                    title: "Who is saving",
                    selection: $viewModel.budgetPersonID,
                    options: people.map { ColorDotOption(id: $0.id, name: $0.userName, hex: $0.color) },
                    accessibilityIdentifier: "setupSavingsPersonPicker"
                )

                SetupAddButton(title: Text("Add savings"), isWorking: viewModel.isSubmitting) {
                    Task {
                        if let source = await viewModel.submit() {
                            addedSources.append(source)
                            viewModel = AddSavingsSourceViewModel(
                                budgetProfileID: budgetProfileID,
                                currencyCode: currencyCode,
                                defaultPersonID: people.first?.id ?? 0,
                                restClient: restClient
                            )
                        }
                    }
                }
                .disabled(!viewModel.canSubmit)
                .accessibilityIdentifier("setupAddSavingsButton")
            }
        }
    }
}

#Preview {
    NavigationStack {
        SavingsSetupStepView(
            budgetProfileID: "preview",
            currencyCode: "USD",
            people: [.with { $0.id = 1; $0.userName = "Alex" }],
            restClient: RESTClient.makePublicClient(baseURL: "http://localhost:1")
        ) {}
    }
}

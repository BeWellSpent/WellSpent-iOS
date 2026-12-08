import SwiftUI
import WellSpentAPI
import WellSpentREST

struct EditPaymentMethodView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable private var viewModel: EditPaymentMethodViewModel
    private let onDone: (Wellspent_V1_PaymentMethod) -> Void

    init(
        method: Wellspent_V1_PaymentMethod,
        restClient: WellSpentREST.Client,
        onDone: @escaping (Wellspent_V1_PaymentMethod) -> Void
    ) {
        _viewModel = Bindable(wrappedValue: EditPaymentMethodViewModel(method: method, restClient: restClient))
        self.onDone = onDone
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $viewModel.name)
                        .accessibilityIdentifier("editPaymentMethodNameField")

                    TextField("Alias (optional)", text: $viewModel.alias)
                        .accessibilityIdentifier("editPaymentMethodAliasField")

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Color").font(.caption).foregroundStyle(.secondary)
                        PresetColorPickerView(hex: $viewModel.color)
                    }
                }

                if viewModel.isManualBalanceAccount {
                    Section {
                        Group {
                            if viewModel.isCard {
                                TextField("Amount owed today", text: $viewModel.openingBalanceText)
                            } else {
                                TextField("Balance today", text: $viewModel.openingBalanceText)
                            }
                        }
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier("editPaymentMethodOpeningBalanceField")
                    } footer: {
                        if viewModel.isCard {
                            Text("What you owe on this card right now. Reports counts charges and payments from today onward.")
                        } else {
                            Text("The money in this account right now, so Home can show your real cash.")
                        }
                    }
                }

                if viewModel.isBankBalanceAccount {
                    Section {
                        if let asOf = viewModel.bankBalanceAsOf {
                            Text("Balance from your bank, as of \(asOf.formatted(date: .abbreviated, time: .shortened))")
                        } else {
                            Text("Balance from your bank. It appears after the next sync.")
                        }
                    }
                    .accessibilityIdentifier("editPaymentMethodBankBalanceNote")
                }

                if let errorMessage = viewModel.errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                            .accessibilityIdentifier("editPaymentMethodErrorMessage")
                    }
                }
            }
            .sheetChrome(Text("Edit Payment Method")) { dismiss() }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task {
                            if let method = await viewModel.submit() {
                                onDone(method)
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
                    .accessibilityIdentifier("saveEditedPaymentMethodButton")
                }
            }
        }
    }
}

#Preview {
    EditPaymentMethodView(
        method: .with {
            $0.id = "preview-pm"
            $0.name = "Chase Visa"
            $0.type = .credit
            $0.alias = "Household Card"
            $0.color = PresetColors.all[2]
        },
        restClient: RESTClient.makePublicClient(baseURL: "http://localhost:1")
    ) { _ in }
}

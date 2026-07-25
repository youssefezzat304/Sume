import SwiftUI

struct PeriodPicker: View {
    @Binding var selection: UsagePeriod

    var body: some View {
        Picker("Period", selection: $selection) {
            ForEach(UsagePeriod.allCases) { period in
                Text(period.displayName).tag(period)
            }
        }
        .pickerStyle(.menu)
        .frame(width: 210)
    }
}

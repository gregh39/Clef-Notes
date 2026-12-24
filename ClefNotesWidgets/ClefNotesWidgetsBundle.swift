//
//  ClefNotesWidgetsBundle.swift
//  ClefNotesWidgets
//
//  Created by Greg Holland on 9/25/26.
//

import WidgetKit
import SwiftUI

@main
struct ClefNotesWidgetsBundle: WidgetBundle {
    var body: some Widget {
        PracticeProgressWidget()
        AllStudentsWidget()
        PracticeTimerLiveActivity()
    }
}

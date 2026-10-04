// The view moved to adawy_ui once it gained its second consumer (pack →
// print, PRINT-BACKEND-SEAM). This re-export shim keeps the pack-owned
// import paths (and the frozen submit_success_view_test) green — the class
// name and constructor are unchanged. Delete call-site by call-site when a
// task already touches them; the test import may keep the shim.
export 'package:adawy_ui/adawy_ui.dart' show SubmitSuccessView;

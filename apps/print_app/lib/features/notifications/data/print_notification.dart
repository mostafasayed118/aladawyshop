import 'package:adawy_core/adawy_core.dart';

/// The app-facing name of the shared notifications row model (P4): pack
/// and print render the identical `public.notifications` 7-column shape,
/// so the parsing lives once in adawy_core's [AdawyNotification] and this
/// alias keeps every existing name/import (page, state, cubit, bell)
/// working unchanged.
typedef PrintNotification = AdawyNotification;

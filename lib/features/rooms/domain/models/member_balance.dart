import 'package:equatable/equatable.dart';

/// One member's standing in a cycle, broken into the four contributions so
/// the UI can explain *why* someone owes what they owe.
class MemberBalance extends Equatable {
  final String uid;
  final String displayName;

  /// Carried forward from the previous cycle — the "age pass" figure.
  final int openingPaise;

  /// What this member spent on the room's behalf.
  final int paidPaise;

  /// This member's share of everything the room consumed.
  final int owedPaise;

  /// Net effect of settle-up payments: positive when they have paid others.
  final int settledPaise;

  const MemberBalance({
    required this.uid,
    required this.displayName,
    this.openingPaise = 0,
    this.paidPaise = 0,
    this.owedPaise = 0,
    this.settledPaise = 0,
  });

  /// Positive when the room owes this member, negative when they owe it.
  int get netPaise => openingPaise + paidPaise - owedPaise + settledPaise;

  bool get isOwed => netPaise > 0;
  bool get owes => netPaise < 0;
  bool get isSettled => netPaise == 0;

  @override
  List<Object?> get props => [
    uid,
    displayName,
    openingPaise,
    paidPaise,
    owedPaise,
    settledPaise,
  ];
}

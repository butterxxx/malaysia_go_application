import 'package:flutter/material.dart';

class AppState extends ChangeNotifier {
  static final AppState instance = AppState._internal();
  AppState._internal();

  // User State
  String userName = "Nur Aisyah";
  String userRole = "Explorer";
  int userXp = 2350;
  int userLevel = 12;
  int userPoints = 2850;
  int visitedAttractionsCount = 36;
  int completedTrailsCount = 8;
  int visitedStatesCount = 9;
  int unlockedBadgesCount = 14;

  // Perform Actions
  void addXp(int amount) {
    userXp += amount;
    notifyListeners();
  }

  bool redeemVoucher(int cost) {
    if (userPoints >= cost) {
      userPoints -= cost;
      notifyListeners();
      return true;
    }
    return false;
  }

  void incrementCheckIn() {
    visitedAttractionsCount++;
    userXp += 50;
    userPoints += 50;
    notifyListeners();
  }
}
import 'package:flutter/material.dart';

class AppState extends ChangeNotifier {
  static final AppState instance = AppState._internal();
  AppState._internal();

  // Core User Properties
  String _userName = 'Explorer';
  int _userXp = 0;
  int _userPoints = 0;
  int _checkInCount = 0;

  // Getters
  String get userName => _userName;
  int get userXp => _userXp;
  int get userPoints => _userPoints;
  int get checkInCount => _checkInCount;

  // Computed Properties for XpProgressionPage
  int get userLevel => (_userXp / 5000).floor() + 1;

  String get userRole {
    if (userLevel >= 10) return 'Legend';
    if (userLevel >= 5) return 'Trailblazer';
    if (userLevel >= 3) return 'Adventurer';
    return 'Explorer';
  }

  // Setters
  set userName(String name) {
    _userName = name;
    notifyListeners();
  }

  set userXp(int xp) {
    _userXp = xp;
    notifyListeners();
  }

  void setUserPoints(int points) {
    _userPoints = points;
    notifyListeners();
  }

  // XP & Points Actions
  void addXp(int amount) {
    _userXp += amount;
    _userPoints += amount; // 1 XP earned = 1 Redeemable Point
    notifyListeners();
  }

  void incrementCheckIn() {
    _checkInCount++;
    addXp(50); // Attraction check-in awards +50 XP
  }

  bool redeemVoucher(int cost) {
    if (_userPoints >= cost) {
      _userPoints -= cost;
      notifyListeners();
      return true;
    }
    return false;
  }
}
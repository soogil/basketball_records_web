import 'package:iggys_point/models/player_model.dart';
import 'package:iggys_point/models/record_model.dart';
import 'package:iggys_point/repositories/player_repository.dart';

PlayerModel player(String id, {int total = 0, int attendance = 0}) =>
    PlayerModel(
      id: id,
      name: id,
      totalScore: total,
      attendanceScore: attendance,
      accumulatedScore: 0,
      winScore: 0,
      seasonTotalGames: 0,
      seasonTotalWins: 0,
      scoreAchieved: false,
    );

class ReviewRepository implements PlayerRepository {
  List<PlayerModel> players = [];
  Future<bool> Function(String)? checkDate;
  Future<List<PlayerModel>> Function()? inactive;
  Future<void> Function()? save;
  Future<void> Function()? restore;
  Future<void> Function()? remove;
  int writes = 0;
  int restores = 0;
  int deletes = 0;
  bool? requireNewDate;
  List<PlayerRecordInput>? saved;
  String? recordsSeason;

  @override
  Future<bool> hasAnyRealRecordOnDate(String date) async =>
      checkDate == null ? false : await checkDate!(date);
  @override
  Future<void> updatePlayerRecords(String date, List<PlayerRecordInput> inputs,
      {bool requireNewDate = false}) async {
    writes++;
    this.requireNewDate = requireNewDate;
    saved = inputs;
    await save?.call();
  }

  Map<String, RecordModel> recordsOnDate = {};
  Map<String, List<RecordModel>> allRecords = {};
  @override
  Future<Map<String, List<RecordModel>>> getAllPlayerRecords() async =>
      allRecords;
  @override
  Future<Map<String, RecordModel>> getRecordsOnDate(String date) async =>
      recordsOnDate;

  @override
  Future<void> removeRecordFromDate(String date) async {
    deletes++;
    await remove?.call();
  }

  @override
  Future<void> addPlayer(String name) async {
    writes++;
  }

  @override
  Future<void> removePlayer(String id) async {
    writes++;
  }

  @override
  Future<void> archivePlayer(String id) async {
    writes++;
  }

  @override
  Future<void> restorePlayer(String id) async {
    restores++;
    await restore?.call();
  }

  @override
  Future<List<PlayerModel>> getInactivePlayers() async =>
      inactive == null ? players : await inactive!();
  @override
  Future<List<String>> getSeasons() async => ['2025'];
  @override
  Future<List<PlayerModel>> getPlayers() async => players;
  @override
  Future<List<PlayerModel>> getPlayersFromYear(String year) async => players;
  @override
  Future<List<RecordModel>> getPlayerRecords(String id) async {
    recordsSeason = 'current';
    return [];
  }

  @override
  Future<List<RecordModel>> getPlayerRecordsFromYear(
      String year, String id) async {
    recordsSeason = year;
    return [];
  }

  @override
  Future<void> archiveAndResetSeason(String season) async {}
}

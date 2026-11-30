#!/usr/bin/env python3
import json
import unittest

import script_v2


class NarrativeContinuityTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        base = json.loads((script_v2.BASE_DIR / "campaign.json").read_text())
        cls.edits = script_v2.load_edits()
        cls.merge = script_v2.Merge(base, cls.edits)
        cls.content = cls.merge.run()
        script_v2.validate(cls.content, cls.edits, cls.merge)
        cls.scenes = {scene["id"]: scene for scene in cls.content["scenes"]}
        cls.lines = cls.content["lines"]

    def text(self, line_ids):
        return " ".join(self.lines[line_id]["text"] for line_id in line_ids)

    def task(self, scene_id, task_id):
        return next(task for task in self.scenes[scene_id]["tasks"]
                    if task["id"] == f"{scene_id}.{task_id}")

    def scene_text(self, scene_id):
        scene = self.scenes[scene_id]
        line_ids = list(scene.get("context", [])) + list(scene.get("intro", []))
        for topic in scene.get("talk", []):
            line_ids += topic["lines"]
        for task in scene["tasks"]:
            line_ids += task.get("lead", []) + task.get("lines", [])
            if task.get("finding"):
                line_ids.append(task["finding"])
        line_ids += scene.get("recap", []) + scene.get("outro", [])
        return self.text(line_ids)

    def test_compiled_narrative_validates(self):
        errors = [issue for issue in self.merge.issues if issue[0] == "error"]
        self.assertEqual(errors, [])

    def test_engine_hunt_has_a_home_and_travel_motive_before_the_reveal(self):
        reels = self.text(self.task("i1_archive", "signals")["lead"])
        self.assertIn("a home", reels)
        self.assertIn("space-fold engine", reels)
        self.assertIn("cross the distance", reels)
        self.assertNotIn("nuclear", self.scene_text("i1_archive").lower())
        self.assertNotIn("Reach Two", self.scene_text("i1_archive"))

    def test_steve_learns_the_contingency_before_refusing_the_notebook(self):
        beach = self.scene_text("c8_beach")
        self.assertIn("never been certain", beach)
        self.assertIn("another use", beach)
        packet = self.task("c7_swap", "packet")
        self.assertEqual(packet["requires"], ["c7_swap.tone"])
        evidence = self.text(packet["lead"] + packet["lines"])
        self.assertIn("sealed packet", evidence)
        self.assertIn("If Meridian fails", evidence)
        self.assertIn("nuclear", evidence)
        self.assertIn("Saren alone", evidence)
        self.assertIn("never received it", evidence)
        self.assertIn("impounded", evidence)
        self.assertIn("cannot issue those orders", evidence)
        refusal = self.task("c8_beach", "refuse")
        self.assertIn("sealed order", self.text(refusal["lines"]))
        self.assertIn("occupation", self.text(self.scenes["c8_rig"]["intro"]))

    def test_hidden_home_explains_coverup_and_ending_cancels_takeover(self):
        survey = self.text(self.task("c10_report", "survey")["lines"])
        self.assertIn("hid Reach Two", survey)
        self.assertIn("inquiry", survey)
        self.assertIn("nuclear", survey)
        report = self.text(self.task("c10_report", "report")["lines"])
        self.assertIn("revoked", report)
        self.assertIn("No occupation", report)
        self.assertIn("No attack", report)
        self.assertIn("Reach Two", report)

    def test_scan_index_is_not_copy_completeness(self):
        ship = self.scene_text("c2_ship")
        station = self.scene_text("c5_station")
        choir = self.scene_text("c9_choir")
        self.assertIn("memory index", ship)
        self.assertIn("Binding runs separately", ship)
        self.assertIn("Last stable binding", station)
        self.assertNotIn("Sixty-one percent of me", ship + station)
        self.assertIn("it wasn’t erasing them", choir)

    def test_choir_holds_the_scan_on_incoming_evidence_before_a_hearing(self):
        intro_ids = self.scenes["c9_choir"]["intro"]
        trigger = self.lines["c9_choir.in.05"]["text"]
        self.assertIn("Nora’s bed", trigger)
        self.assertIn("Iris", trigger)
        self.assertIn("lose her borrowed memories", trigger)
        self.assertLess(intro_ids.index("c9_choir.in.05"), intro_ids.index("c9_choir.in.02"))
        self.assertIn("Hold the scan", self.lines["c9_choir.in.02"]["text"])
        intro = self.text(intro_ids)
        self.assertIn("hearing", intro)
        self.assertIn("straps stayed fastened", intro)
        self.assertIn("hatch is closed", intro)
        self.assertNotIn("straps snapped open", intro)
        self.assertNotIn("bulkhead just unlocked", intro)
        self.assertNotIn("seal is suspended", intro)
        self.assertEqual(self.lines["c9_choir.in.09"]["delivery"], "intercom")
        review_rule = self.text(self.task("i1_archive", "reset")["lead"])
        self.assertIn("pause a scan", review_rule)
        self.assertIn("hearing", review_rule)

    def test_choir_hearing_protects_choices_not_just_changed_recordings(self):
        truth = self.task("c9_choir", "truth")
        lead = self.text(truth["lead"])
        self.assertIn("Gus", lead)
        self.assertIn("erased", lead)
        self.assertIn("Iris chose to free Nora", lead)
        self.assertIn("cost her memories", lead)
        self.assertIn("choice belongs to her", lead)
        self.assertIn("preserve people", lead)
        self.assertEqual(len(truth["puzzle"]["stages"]), 2)
        judgment = truth["puzzle"]["stages"][1]
        selected = [judgment["pieces"][i] for i in judgment["answer"]]
        self.assertEqual(selected, [
            "Free Nora despite losing borrowed memories",
            "Iris’s new choice and identity",
            "His memories and consent",
        ])
        verdict_ids = truth["lines"]
        self.assertLess(verdict_ids.index("c9_choir.truth.03"),
                        verdict_ids.index("c9_choir.truth.01"))
        self.assertLess(verdict_ids.index("c9_choir.truth.01"),
                        verdict_ids.index("c9_choir.truth.04"))
        verdict = self.lines["c9_choir.truth.01"]["text"]
        for decision in ("Reconciliation must be a choice", "authority on Long Patience",
                         "Release Steve", "Open the Gallery", "Wake"):
            self.assertIn(decision, verdict)
        self.assertIn("straps opened", self.lines["c9_choir.truth.04"]["text"])
        self.assertIn("does not command the fleet", self.text(verdict_ids))

    def test_stephen_forgets_from_his_failed_binding_not_steves_scan(self):
        intro = self.text(self.scenes["c9_choir"]["intro"])
        self.assertIn("My binding was failing", intro)
        self.assertIn("before you sat down", intro)
        self.assertNotIn("He was the one losing them, not me", intro)

    def test_gallery_release_applies_to_every_nonconsenting_source(self):
        truth = self.task("c9_choir", "truth")
        for line_id, speaker in (("c9_choir.truth.lead.10", "nora"),
                                 ("c9_choir.truth.lead.11", "iris")):
            self.assertIn(line_id, truth["lead"])
            self.assertEqual(self.lines[line_id]["speaker"], speaker)
            self.assertEqual(self.lines[line_id]["delivery"], "intercom")
        ruling = self.text(truth["lines"])
        self.assertIn("No sleeper agreed", ruling)
        self.assertIn("separate people", ruling)
        self.assertIn("every bed", ruling)
        self.assertIn("release does not depend on the echoes accepting", ruling)
        self.assertLess(truth["lines"].index("c9_choir.truth.07"),
                        truth["lines"].index("c9_choir.truth.01"))
        self.assertLess(truth["lines"].index("c9_choir.truth.08"),
                        truth["lines"].index("c9_choir.truth.01"))
        self.assertNotIn("refusing restoration to release", self.lines["c9_choir.in.02"]["text"])

    def test_voluntary_independent_binding_is_seeded_and_does_not_restore_lost_memories(self):
        seed = self.text(self.task("i1_archive", "reset")["lead"])
        self.assertIn("working record can be bound", seed)
        self.assertIn("rule, not a limit of the equipment", seed)
        hearing = self.text(self.task("c9_choir", "truth")["lines"])
        self.assertIn("will not reset", hearing)
        self.assertIn("cannot return what has already faded", hearing)
        ending = self.text(self.scenes["c10_report"]["outro"])
        self.assertIn("copies who chose it", ending)
        self.assertIn("shore relays", ending)
        self.assertIn("Nothing already lost has been restored", ending)
        outro = self.scenes["c10_report"]["outro"]
        self.assertLess(outro.index("c10_report.out.07"), outro.index("epilogue.in.01"))

    def test_live_show_buys_a_hearing_not_the_fleets_final_destination(self):
        rig = self.text(self.scenes["c8_rig"]["intro"])
        self.assertIn("control pattern", rig)
        self.assertIn("Neither moved anything", rig)
        self.assertIn("fresh version through their receiver", rig)
        report_intro = self.text(self.scenes["c10_report"]["intro"])
        self.assertIn("Vigil has acknowledged the live reading", report_intro)
        self.assertIn("holding position", report_intro)
        self.assertIn("mission report", report_intro)

    def test_saren_reaches_shore_after_suspension_without_an_unexplained_escape(self):
        outro = self.scenes["c10_live"]["outro"]
        escape = self.lines["c10_live.out.11"]
        self.assertEqual(escape["delivery"], "narration")
        self.assertIn("no detention order", escape["text"])
        self.assertLess(outro.index("c10_live.out.01"), outro.index("c10_live.out.11"))
        self.assertLess(outro.index("c10_live.out.11"), outro.index("c10_live.out.05"))

    def test_wicks_phrase_puzzle_does_not_claim_to_translate_a_history_alone(self):
        wick = self.task("c9_choir", "wick")
        lines = wick["lines"]
        self.assertLess(lines.index("c9_choir.wick.05"), lines.index("c9_choir.wick.02"))
        self.assertLess(lines.index("c9_choir.wick.06"), lines.index("c9_choir.wick.02"))
        interpretation = self.text(lines)
        self.assertIn("phrase boundaries, not the whole language", interpretation)
        self.assertIn("archives give us the names", interpretation)
        self.assertIn("replies", interpretation)

    def test_grid_power_finding_stays_within_the_meter_evidence(self):
        power = self.task("c3_archive", "power")
        finding = self.lines[power["finding"]]["text"]
        self.assertIn("grid power", finding)
        self.assertIn("not in this record", finding)
        self.assertNotIn("it runs on less power", finding)

    def test_nora_alibi_uses_stolen_credentials(self):
        order = self.task("c1_escape", "order")
        order_text = " ".join([
            order["goal"], order["background"], order["prompt"],
            self.text(order["lead"] + order["lines"] + [order["finding"]]),
        ])
        self.assertIn("staff credential", order_text)
        self.assertIn("same minute", order_text)
        self.assertNotIn("could have signed", order_text)

    def test_the_chair_does_not_announce_final_progress_before_the_escape(self):
        intro = self.text(self.scenes["c2_ship"]["intro"]).lower()
        self.assertNotIn("sixty-one percent", intro)
        self.assertIn("fifty-nine", self.text(self.task("c2_ship", "escape")["lead"]).lower())

    def test_nora_distinguishes_the_silence_from_the_time_in_the_gallery(self):
        recap = self.text(self.scenes["i2_nora"]["recap"])
        self.assertNotIn("quiet for eighteen months", recap)
        self.assertIn("thirteen months", recap)

    def test_paper_evidence_and_mail_source_are_legally_specific(self):
        house = self.scene_text("c3_house")
        archive = self.scene_text("c3_archive")
        self.assertIn("sworn hearing transcript", house)
        self.assertIn("private car-to-station handset", house)
        self.assertIn("May third", archive)
        self.assertIn("clerk’s stamp", archive)

    def test_lyles_game_attendance_is_not_proof_of_replacement(self):
        case = self.task("c3_house", "rules")
        evidence = self.text(case["lead"] + [case["finding"]])
        self.assertIn("clinic", evidence)
        self.assertIn("citation", evidence)
        self.assertIn("same minute", evidence)
        self.assertNotIn("sign-in book", self.lines[case["finding"]]["text"])

    def test_calendar_and_room_order_stay_consistent(self):
        aftermath = self.edits["storybooks"]["aftermath"]["panels"]
        aftermath_text = " ".join(line for panel in aftermath for line in panel)
        self.assertIn("Three weeks ago", aftermath_text)
        self.assertIn("dubbed her phone voicemail onto a cassette", aftermath_text)
        self.assertIn("two afternoons later", self.scene_text("c4_safe"))
        self.assertIn("control room", self.scene_text("c5_station"))
        self.assertIn("five weeks ago", self.task("c5_station", "halcyon")["background"])

    def test_helen_leaves_the_message_before_frank_logs_it(self):
        phone = self.task("p_bay", "message")
        self.assertIn("p_bay.out.01", phone["lines"])
        self.assertIn("Eleven-twenty", self.lines[phone["finding"]]["text"])
        self.assertNotIn("p_bay.out.01", self.scenes["p_bay"]["outro"])

    def test_breakfast_opens_with_one_live_greeting_and_coffee(self):
        kitchen = self.scenes["c1_flat"]
        first = [self.lines[i] for i in kitchen["context"] + kitchen["intro"]]
        self.assertEqual([(line["speaker"], line["text"]) for line in first[:3]], [
            ("iris", "Good morning, sleepyhead."),
            ("steve", "Morning, Nor."),
            ("iris", "Coffee’s on the stove. I made it strong, the way you like it."),
        ])
        self.assertEqual(self.scene_text("c1_flat").count("Morning, Nor."), 1)
        self.assertNotIn("three in the morning", kitchen["card"]["chapter"]["when"].lower())
        self.assertTrue(any(not topic["after"] for topic in kitchen["talk"] if topic["speaker"] == "iris"))

    def test_helen_is_on_the_optional_recorder_not_the_critical_path(self):
        kitchen = self.scenes["c1_flat"]
        recorder = self.task("c1_flat", "compare")
        self.assertIn("c1_flat.in.01", recorder.get("optional_playback", {}).get("lines", []))
        mandatory = kitchen["context"] + kitchen["intro"] + kitchen["outro"]
        for task in kitchen["tasks"]:
            mandatory += task["lead"] + task["lines"]
        self.assertNotIn("c1_flat.in.01", mandatory)
        self.assertNotIn("Three in the morning.", self.text(mandatory))

    def test_nora_morning_departure_return_and_pier_walk_are_consistent(self):
        kitchen = self.scenes["c1_flat"]
        task_ids = [task["id"] for task in kitchen["tasks"]]
        self.assertEqual(task_ids, ["c1_flat.saturday", "c1_flat.sunday", "c1_flat.compare", "c1_flat.walk"])
        walk = self.task("c1_flat", "walk")
        self.assertEqual(walk["requires"], ["c1_flat.compare"])
        compare_text = self.text(self.task("c1_flat", "compare")["lines"])
        self.assertIn("whole morning while Nora was away", compare_text)
        self.assertIn("I’m back!", compare_text)
        self.assertIn("under the newspaper", compare_text)

    def test_shaw_onboarding_wen_backstory_notebook_custody_and_vault_security(self):
        opening_text = " ".join(line for panel in self.edits["storybooks"]["opening"]["panels"] for line in panel)
        self.assertIn("pocket notebook", opening_text)
        self.assertIn("locked tin box", opening_text)
        self.assertIn("bakery safe", self.scene_text("c6_jail"))
        gate_text = self.scene_text("c7_gate")
        self.assertIn("Dr. Lin Wen", gate_text)
        self.assertIn("registered mail pouch", gate_text)
        self.assertIn("Why are there two of you?", gate_text)
        self.assertIn("Hand me your tape, Mercer", gate_text)
        self.assertIn("Chinese delegation", self.scene_text("c7_swap"))
        lab_text = self.scene_text("c8_lab")
        self.assertIn("Secret Service checkpoints", lab_text)
        self.assertIn("locked diplomatic case", lab_text)
        self.assertIn("Meridian annex", lab_text)
        self.assertIn("Sentinel Point vault", self.scene_text("c8_beach"))
        self.assertIn("Sentinel Point check-in", [t["topic"] for t in self.scenes["c9_gallery"]["talk"]])

    def test_resync_wake_and_missing_companions_are_explained(self):
        self.assertIn("boathouse phone rang once", self.scene_text("c3_archive"))
        iris = self.scene_text("c6_iris")
        self.assertIn("re-sync window passed", iris)
        self.assertIn("escorted you below later", iris)
        self.assertIn("Monday, November fifth", self.scene_text("i2_nora"))
        wake_context = self.text(self.scenes["c9_wake"]["context"])
        self.assertIn("Iris stayed", wake_context)
        self.assertIn("Pell and Biscuit", wake_context)

    def test_voicemail_copy_wind_dub_and_ferry_are_physical(self):
        self.assertIn("personal copy Rook made", self.scene_text("c8_beach"))
        town = self.scene_text("c10_town")
        self.assertIn("Shore dub from the original take", town)
        self.assertIn("shore phone", town)
        live_recap = self.text(self.scenes["c10_live"]["recap"])
        self.assertIn("wind was a dub", live_recap)
        self.assertIn("answered it live", live_recap)
        self.assertNotIn("None of it recorded", live_recap)
        bait = self.task("epilogue", "bait")
        self.assertIn("morning ferry", self.lines[bait["finding"]]["text"])
        self.assertIn("already gone", self.lines[bait["finding"]]["text"])

    def test_smaller_cross_chapter_cues_remain_unambiguous(self):
        self.assertIn("personally circled", self.task("c6_jail", "crossword")["prompt"])
        self.assertIn("bait bucket", self.scene_text("c7_gate"))
        self.assertNotIn("old woman was walking a dog", self.scene_text("c7_gate"))
        self.assertIn("bait bucket", self.scene_text("c8_lab"))
        relay = self.task("c10_station", "relay")
        relay_text = " ".join([relay["background"], self.text(relay["lead"]),
                              self.lines[relay["finding"]]["text"]])
        self.assertIn("test signal", relay_text)
        self.assertNotIn("cue four today", relay_text)
        self.assertIn("Pier and Orchard", self.text(self.scenes["c10_town"]["recap"]))


if __name__ == "__main__":
    unittest.main()

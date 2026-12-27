-- Who rides where (DPS Enhanced, 2026-12-27). Read by server/crowd.lua.
--
-- Every station in shared/stations.lua has an `area`; the people come from that area's lists.
-- All of them are the game's own, picked from their photos: fully dressed, nobody who looks like
-- they live on the street. Not used: the ones the ped packs on the server replace.
return {
    rareOneIn = 14,     -- each pick has a one in this many chance of `rare`
    localShare = 75,    -- % of the others from the area itself; the rest from `anywhere`

    -- The later it gets, the fewer people, and the more of them from `rough`. The first one whose
    -- hour has come counts. stand, bench and hall: from and to how many at one stop, on its feet, on
    -- the benches and inside. car: the same for each carriage. riders: for a whole train instead.
    times = {
        { name = 'late',    from = 23, till = 6,  rough = 90, stand = { 2, 4 }, seated = { stand = { 1, 2 }, bench = { 1, 1 }, hall = { 1, 2 } }, riders = { 1, 3 } },
        { name = 'evening', from = 19, till = 23, rough = 25, stand = { 2, 4 }, bench = { 1, 3 }, hall = { 2, 3 }, car = { 0, 2 } },
        { name = 'day',     from = 6,  till = 19, rough = 0,  stand = { 3, 7 }, bench = { 3, 5 }, hall = { 4, 6 } },
    },

    -- One stop's own hours. The two platforms of the big Los Santos station: `stand` and `bench` are for each
    -- platform (never fewer than 7 together), `hall` is inside (never fewer than 10). Damon 2026-12-27.
    stopTimes = {
        ['0:2357'] = {
            { name = 'late',    from = 23, till = 6,  rough = 70, stand = { 4, 5 }, bench = { 3, 4 }, hall = { 10, 12 } },
            { name = 'rush',    from = 6,  till = 9,  rough = 0,  stand = { 8, 9 }, bench = { 4, 5 }, hall = { 20, 22 } },
            { name = 'day',     from = 9,  till = 16, rough = 0,  stand = { 6, 7 }, bench = { 3, 4 }, hall = { 14, 16 } },
            { name = 'rush',    from = 16, till = 19, rough = 0,  stand = { 8, 9 }, bench = { 4, 5 }, hall = { 20, 22 } },
            { name = 'evening', from = 19, till = 23, rough = 35, stand = { 5, 6 }, bench = { 3, 4 }, hall = { 12, 13 } },
        },
    },
    sameHours = { ['0:2925'] = '0:2357' },
    -- Our own add-on people, two of them inside at a time (seen in their photos: whole and dressed).
    ours = {
        ['0:2357'] = { 'csb_denise_friend', 'u_f_y_hotposh_01', 'u_f_y_jewelass_01', 'u_f_y_poppymich' },
    },

    -- A stop's own hours, by area; used instead of `times`. roughMost: no more than this many of them.
    -- Paleto Bay lives by its commuters: busy in the morning and when they come home, calm at night.
    areaTimes = {
        paleto = {
            { name = 'late',    from = 23, till = 6,  rough = 25, roughMost = 1, stand = { 1, 2 }, bench = { 1, 2 }, hall = { 2, 3 } },
            { name = 'rush',    from = 6,  till = 9,  rough = 0,  stand = { 5, 8 }, bench = { 4, 6 }, hall = { 6, 8 } },
            { name = 'day',     from = 9,  till = 17, rough = 0,  stand = { 2, 4 }, bench = { 2, 3 }, hall = { 3, 5 } },
            { name = 'rush',    from = 17, till = 19, rough = 0,  stand = { 5, 8 }, bench = { 4, 6 }, hall = { 6, 8 } },
            { name = 'evening', from = 19, till = 23, rough = 0,  stand = { 2, 3 }, bench = { 1, 3 }, hall = { 3, 4 } },
        },
    },

    -- Late at night. Hard faces, but dressed: no masks, no bare chests, nobody who lives on the street.
    rough = {
        country = {
            women = { 'g_f_importexport_01', 'g_f_y_vagos_01', 'a_f_y_eastsa_01', 'a_f_y_soucent_02' },
            men = { 'g_m_y_lost_01', 'g_m_y_lost_02', 'g_m_y_lost_03', 'g_m_m_genthug_01', 'u_m_y_tattoo_01', 'g_m_m_armlieut_01', 'g_m_y_mexgang_01', 'g_m_y_salvagoon_02',
                'a_m_m_eastsa_02', 's_m_y_dealer_01', 'g_m_m_armgoon_01', 'g_m_y_mexgoon_01' },
        },
        city = {
            women = { 'g_f_y_ballas_01', 'g_f_y_families_01', 'g_f_y_vagos_01', 'g_f_importexport_01', 'a_f_y_soucent_02', 'a_f_y_eastsa_01' },
            men = { 'g_m_y_ballaeast_01', 'g_m_y_ballaorig_01', 'g_m_y_famca_01', 'g_m_y_famdnf_01', 'g_m_y_famfor_01', 'g_m_y_korean_01', 'g_m_y_korean_02', 'g_m_y_korlieut_01',
                'g_m_m_chigoon_01', 'g_m_m_chigoon_02', 'g_m_y_azteca_01', 'g_m_y_mexgoon_02', 'g_m_y_salvagoon_03', 'g_m_y_strpunk_01', 'g_m_y_strpunk_02', 'g_m_y_armgoon_02',
                'g_m_m_casrn_01', 'a_m_m_og_boss_01', 'a_m_y_mexthug_01', 'a_m_y_soucent_02', 's_m_y_dealer_01', 'u_m_y_tattoo_01', 'g_m_m_armgoon_01', 'a_m_m_eastsa_02' },
        },
    },

    areas = {
        -- a middle-income town, many of them commuting to the city
        paleto = {
            women = { 'a_f_y_business_01', 'a_f_y_business_02', 'a_f_y_business_04', 'a_f_m_business_02', 'a_f_m_ktown_01', 'a_f_m_ktown_02',
                'a_f_y_gencaspat_01', 'a_f_o_genstreet_01', 'a_f_m_downtown_01', 'a_f_m_tourist_01', 'a_f_y_hipster_03', 's_f_y_scrubs_01',
                's_f_y_shop_mid', 's_f_m_studioassist_01', 'a_f_m_soucentmc_01', 'a_f_m_genbiker_01' },
            men = { 'a_m_m_business_01', 'a_m_y_business_01', 'a_m_y_business_02', 'a_m_y_busicas_01', 'a_m_y_gencaspat_01', 'a_m_y_genstreet_01',
                'a_m_o_genstreet_01', 'a_m_m_indian_01', 'a_m_m_golfer_01', 'a_m_m_ktown_01', 'a_m_m_prolhost_01', 'a_m_m_farmer_01',
                's_m_m_postal_01', 's_m_m_lathandy_01', 's_m_m_doctor_01', 'a_m_y_eastsa_01', 'a_m_y_vinewood_03' },
        },
        -- rural
        sandy = {
            women = { 'a_f_m_genbiker_01', 'a_f_m_eastsa_01', 'a_f_m_eastsa_02', 'a_f_o_indian_01', 's_f_m_warehouse_01', 's_f_m_autoshop_01',
                'a_f_m_tourist_01', 's_f_m_studioassist_01', 'a_f_y_eastsa_03', 'a_f_m_ktown_01' },
            men = { 'a_m_m_farmer_01', 'a_m_m_genbiker_01', 'a_m_m_mexcntry_01', 'a_m_m_mexlabor_01', 's_m_m_cntrybar_01', 's_m_m_fieldworker_01',
                's_m_m_gardener_01', 's_m_m_autoshop_02', 'a_m_m_indian_01', 'a_m_y_vinewood_03', 's_m_m_lathandy_01', 'a_m_m_socenlat_01' },
        },
        city = {
            women = { 'a_f_y_business_01', 'a_f_y_business_02', 'a_f_y_business_03', 'a_f_y_business_04', 'a_f_m_business_02', 'a_f_y_femaleagent',
                'a_f_m_downtown_01', 'a_f_y_indian_01', 'a_f_y_hipster_01', 'a_f_y_hipster_04', 'a_f_m_ktown_02', 's_f_y_scrubs_01', 's_f_m_shop_high',
                's_f_y_shop_low', 'a_f_y_bevhills_01', 'a_f_y_vinewood_01' },
            men = { 'a_m_m_business_01', 'a_m_y_business_01', 'a_m_y_business_02', 'a_m_y_business_03', 'a_m_y_busicas_01', 'a_m_m_prolhost_01',
                'a_m_m_bevhills_02', 'a_m_m_tourist_01', 'a_m_m_indian_01', 'a_m_y_hipster_01', 'a_m_y_hipster_03', 'a_m_y_stbla_02', 'a_m_y_latino_01',
                'a_m_y_ktown_01', 's_m_m_janitor', 'a_m_y_hasjew_01', 's_m_m_ups_01', 's_m_y_barman_01' },
        },
        south = {
            women = { 'a_f_m_soucent_01', 'a_f_m_soucentmc_01', 'a_f_o_soucent_01', 'a_f_o_soucent_02', 'a_f_y_soucent_01', 'a_f_m_eastsa_01',
                'a_f_m_eastsa_02', 'a_f_y_eastsa_01', 'a_f_y_eastsa_03', 's_f_m_fembarber', 'a_f_y_studioparty_02', 's_f_m_sweatshop_01', 's_f_m_maid_01' },
            men = { 'a_m_m_soucent_01', 'a_m_m_soucent_02', 'a_m_m_soucent_03', 'a_m_m_soucent_04', 'a_m_o_soucent_01', 'a_m_y_soucent_01',
                'a_m_y_soucent_02', 'a_m_y_soucent_03', 'a_m_y_soucent_04', 'a_m_m_eastsa_02', 'a_m_m_socenlat_01', 'a_m_y_stlat_01',
                'a_m_m_afriamer_01', 'a_m_y_downtown_01', 'a_m_y_eastsa_02', 's_m_m_hairdress_01' },
        },
        korean = {
            women = { 'a_f_m_ktown_01', 'a_f_m_ktown_02', 'a_f_o_ktown_01', 'a_f_y_business_04', 'a_f_y_hipster_02', 'a_f_y_vinewood_03', 's_f_y_shop_low', 's_f_y_clubbar_01' },
            men = { 'a_m_m_ktown_01', 'a_m_o_ktown_01', 'a_m_y_ktown_01', 'a_m_y_ktown_02', 'a_m_y_hipster_02', 'a_m_y_stbla_02', 's_m_y_busboy_01', 's_m_y_waiter_01' },
        },
        beach = {
            women = { 'a_f_y_tennis_01', 'a_f_y_gencaspat_01', 'a_f_m_tourist_01', 'a_f_y_hipster_03', 'a_f_y_hipster_02', 'a_f_y_vinewood_02', 's_f_y_clubbar_02', 'a_f_y_soucent_01' },
            men = { 'a_m_y_beachvesp_01', 'a_m_y_beachvesp_02', 'a_m_y_skater_02', 'a_m_m_tourist_01', 'a_m_m_polynesian_01', 'a_m_y_polynesian_01',
                'a_m_y_runner_02', 'a_m_y_stwhi_02', 'a_m_y_cyclist_01', 'a_m_y_gay_02' },
        },
        rich = {
            women = { 'a_f_m_bevhills_01', 'a_f_m_bevhills_02', 'a_f_y_bevhills_01', 'a_f_y_bevhills_02', 'a_f_y_bevhills_03', 'a_f_y_bevhills_04',
                'a_f_y_scdressy_01', 'a_f_y_smartcaspat_01', 'a_f_y_vinewood_04', 'a_f_y_golfer_01', 's_f_m_shop_high', 'a_f_y_femaleagent' },
            men = { 'a_m_m_bevhills_01', 'a_m_m_bevhills_02', 'a_m_y_bevhills_01', 'a_m_y_bevhills_02', 'a_m_y_vinewood_01', 'a_m_y_vinewood_04',
                'a_m_y_smartcaspat_01', 'a_m_m_golfer_01', 'a_m_y_golfer_01', 'a_m_y_stbla_02', 'a_m_y_vindouche_01', 's_m_y_valet_01', 'a_m_m_malibu_01' },
        },
        airport = {
            women = { 's_f_y_airhostess_01', 'a_f_m_tourist_01', 'a_f_y_business_02', 'a_f_m_ktown_02', 'a_f_o_indian_01', 'a_f_m_prolhost_01', 'a_f_m_bevhills_01', 'a_f_y_gencaspat_01' },
            men = { 's_m_m_pilot_01', 's_m_y_airworker', 'a_m_m_tourist_01', 'a_m_y_business_03', 'a_m_m_business_01', 'a_m_m_indian_01', 'a_m_m_paparazzi_01', 'a_m_m_hasjew_01' },
        },
        docks = {
            women = { 's_f_m_warehouse_01', 's_f_m_sweatshop_01', 's_f_m_autoshop_01', 'a_f_m_eastsa_02', 's_f_m_maid_01', 'a_f_m_genbiker_01' },
            men = { 's_m_m_dockwork_01', 's_m_y_dockwork_01', 's_m_m_warehouse_01', 's_m_y_construct_01', 's_m_y_garbage', 's_m_m_lathandy_01', 's_m_m_gentransport', 's_m_m_janitor' },
        },
    },

    anywhere = {
        women = { 'a_f_o_genstreet_01', 'a_f_y_hipster_02', 'a_f_y_indian_01', 'a_f_y_soucent_01', 'a_f_m_soucent_01', 'a_f_m_downtown_01',
            'a_f_o_ktown_01', 'a_f_y_eastsa_03', 'a_f_y_vinewood_03', 'a_f_y_bevhills_05', 's_f_y_casino_01', 's_f_m_maid_01', 'a_f_y_epsilon_01' },
        men = { 'a_m_y_genstreet_01', 'a_m_y_genstreet_02', 'a_m_o_genstreet_01', 'a_m_y_indian_01', 'a_m_y_latino_01', 'a_m_y_clubcust_04',
            'a_m_m_hasjew_01', 'a_m_m_soucent_04', 'a_m_y_carclub_01', 'a_m_y_stlat_01', 'a_m_y_studioparty_01', 'a_m_y_vinewood_02', 's_m_m_studioprod_01', 's_m_y_chef_01' },
    },

    rare = {
        women = { 'u_f_o_moviestar', 'u_f_y_princess', 'a_f_y_carclub_01', 's_f_y_movprem_01' },
        men = { 'u_m_m_spyactor', 'u_m_o_filmnoir', 'u_m_o_finguru_01', 'u_m_m_jesus_01', 'u_m_y_baygor', 'u_m_y_burgerdrug_01', 'u_m_y_mani',
            'u_m_y_pogo_01', 'u_m_y_rsranger_01', 's_m_m_movspace_01', 's_m_y_mime', 's_m_m_mariachi_01', 's_m_m_strperf_01', 's_m_y_clown_01',
            's_m_m_strpreach_01', 's_m_m_movprem_01', 'a_m_y_epsilon_01', 's_m_m_scientist_01' },
    },
}

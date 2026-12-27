-- Who rides where (DPS Enhanced, 2026-12-27). Read by client/ridertools.lua.
--
-- Every station in shared/stations.lua has an `area`; the people come from that area's lists.
-- All of them are the game's own. Not used: the ones the ped packs on the server replace.
return {
    rareOneIn = 12,     -- each pick has a one in this many chance of `rare`
    localShare = 70,    -- % of the others from the train's own area; the rest from `anywhere`

    areas = {
        -- a middle-income town, many of them commuting to the city
        paleto = {
            women = { 'a_f_y_business_01', 'a_f_y_business_04', 'a_f_m_business_02', 'a_f_m_genstreet_01', 'a_f_y_smartcaspat_01',
                's_f_y_scrubs_01', 'a_f_o_genstreet_01', 'a_f_m_downtown_01', 'a_f_y_indian_01', 'a_f_m_ktown_02', 'a_f_m_soucent_02',
                's_f_y_shop_mid', 's_f_m_retailstaff_01', 'a_f_y_hiker_01' },
            men = { 'a_m_m_business_01', 'a_m_y_business_01', 'a_m_y_business_02', 'a_m_y_busicas_01', 'a_m_y_smartcaspat_01', 'a_m_y_genstreet_01',
                'a_m_m_genfat_01', 'a_m_o_genstreet_01', 'a_m_m_indian_01', 'a_m_m_afriamer_01', 'a_m_y_latino_01', 'a_m_m_ktown_01',
                's_m_m_postal_01', 's_m_m_lathandy_01', 'a_m_y_hiker_01' },
        },
        -- rural
        sandy = {
            women = { 'a_f_m_salton_01', 'a_f_o_salton_01', 'a_f_y_rurmeth_01', 's_f_y_migrant_01', 'a_f_m_genbiker_01', 'a_f_m_fatwhite_01',
                'a_f_m_fatbla_01', 'a_f_y_hippie_01', 'a_f_m_eastsa_01', 's_f_m_warehouse_01', 'a_f_o_indian_01' },
            men = { 'a_m_m_salton_01', 'a_m_m_salton_02', 'a_m_m_salton_03', 'a_m_m_salton_04', 'a_m_o_salton_01', 'a_m_y_salton_01',
                's_m_m_migrant_01', 'a_m_m_mexlabor_01', 'a_m_m_mexcntry_01', 'a_m_m_genbiker_01', 'a_m_m_rurmeth_01', 'a_m_y_motox_01',
                'a_m_o_soucent_02', 'a_m_m_farmer_01', 'a_m_m_hillbilly_01', 'a_m_m_hillbilly_02', 's_m_m_trucker_01', 's_m_m_fieldworker_01' },
        },
        city = {
            women = { 'a_f_y_business_01', 'a_f_y_business_02', 'a_f_y_business_03', 'a_f_y_business_04', 'a_f_m_business_02',
                'a_f_m_downtown_01', 'a_f_y_tourist_01', 'a_f_y_indian_01', 'a_f_y_hipster_01', 'a_f_y_hipster_04', 'a_f_m_ktown_02', 's_f_y_scrubs_01' },
            men = { 'a_m_m_business_01', 'a_m_y_business_01', 'a_m_y_business_02', 'a_m_y_business_03', 'a_m_y_busicas_01', 'a_m_y_downtown_01',
                'a_m_m_tourist_01', 'a_m_m_indian_01', 'a_m_y_hipster_01', 'a_m_y_stbla_01', 'a_m_y_latino_01', 'a_m_y_ktown_01', 's_m_m_janitor' },
        },
        south = {
            women = { 'a_f_m_soucent_01', 'a_f_m_soucent_02', 'a_f_o_soucent_01', 'a_f_o_soucent_02', 'a_f_y_soucent_01', 'a_f_y_soucent_02',
                'a_f_y_soucent_03', 'a_f_m_eastsa_01', 'a_f_m_eastsa_02', 'a_f_y_eastsa_01', 'a_f_y_eastsa_03' },
            men = { 'a_m_m_soucent_01', 'a_m_m_soucent_02', 'a_m_m_soucent_03', 'a_m_o_soucent_01', 'a_m_o_soucent_03', 'a_m_y_soucent_01',
                'a_m_y_soucent_02', 'a_m_y_soucent_04', 'a_m_m_eastsa_01', 'a_m_m_eastsa_02', 'a_m_m_socenlat_01', 'a_m_y_stlat_01', 'a_m_m_stlat_02' },
        },
        korean = {
            women = { 'a_f_m_ktown_01', 'a_f_m_ktown_02', 'a_f_o_ktown_01', 'a_f_y_business_04', 'a_f_y_hipster_02', 'a_f_y_vinewood_03' },
            men = { 'a_m_m_ktown_01', 'a_m_o_ktown_01', 'a_m_y_ktown_01', 'a_m_y_ktown_02', 'a_m_y_hipster_02', 'a_m_y_stbla_02' },
        },
        beach = {
            women = { 'a_f_m_beach_01', 'a_f_y_beach_01', 'a_f_y_skater_01', 'a_f_y_tourist_02', 'a_f_y_yoga_01', 'a_f_y_fitness_01', 'a_f_m_bodybuild_01', 'a_f_y_hipster_03' },
            men = { 'a_m_m_beach_01', 'a_m_y_beach_01', 'a_m_y_beach_03', 'a_m_y_beachvesp_01', 'a_m_y_beachvesp_02', 'a_m_y_surfer_01',
                'a_m_m_skater_01', 'a_m_y_skater_01', 'a_m_y_skater_02', 'a_m_y_runner_01', 'a_m_y_polynesian_01' },
        },
        rich = {
            women = { 'a_f_m_bevhills_01', 'a_f_m_bevhills_02', 'a_f_y_bevhills_01', 'a_f_y_bevhills_02', 'a_f_y_bevhills_04', 'a_f_y_vinewood_01',
                'a_f_y_vinewood_02', 'a_f_y_scdressy_01', 'a_f_y_indian_01', 'a_f_y_golfer_01', 's_f_m_shop_high' },
            men = { 'a_m_m_bevhills_01', 'a_m_m_bevhills_02', 'a_m_y_bevhills_01', 'a_m_y_bevhills_02', 'a_m_m_malibu_01', 'a_m_y_vinewood_01',
                'a_m_y_vinewood_02', 'a_m_y_vinewood_03', 'a_m_y_gay_01', 'a_m_m_golfer_01', 'a_m_y_stbla_02', 'a_m_y_indian_01' },
        },
        airport = {
            women = { 'a_f_y_tourist_01', 'a_f_y_tourist_02', 'a_f_m_tourist_01', 's_f_y_airhostess_01', 'a_f_y_business_02', 'a_f_m_ktown_02', 'a_f_o_indian_01', 'a_f_m_soucent_02' },
            men = { 'a_m_m_tourist_01', 's_m_m_pilot_01', 's_m_y_airworker', 'a_m_y_business_03', 'a_m_m_business_01', 'a_m_m_indian_01', 'a_m_m_polynesian_01', 'a_m_m_afriamer_01' },
        },
        docks = {
            women = { 's_f_y_factory_01', 's_f_m_warehouse_01', 's_f_m_sweatshop_01', 'a_f_m_eastsa_02', 'a_f_m_soucent_01' },
            men = { 's_m_m_dockwork_01', 's_m_y_dockwork_01', 's_m_m_warehouse_01', 's_m_y_construct_01', 's_m_y_construct_02', 's_m_m_lathandy_01', 's_m_m_gentransport' },
        },
    },

    anywhere = {
        women = { 'a_f_y_genhot_01', 'a_f_o_genstreet_01', 'a_f_m_genstreet_01', 'a_f_y_hipster_02', 'a_f_y_indian_01', 'a_f_m_ktown_01',
            'a_f_m_fatbla_01', 'a_f_y_eastsa_02', 'a_f_y_soucent_01', 'a_f_m_tourist_01', 'a_f_y_smartcaspat_01', 's_f_m_maid_01' },
        men = { 'a_m_y_genstreet_01', 'a_m_y_genstreet_02', 'a_m_o_genstreet_01', 'a_m_m_genfat_01', 'a_m_m_fatlatin_01', 'a_m_y_stbla_01',
            'a_m_y_stwhi_01', 'a_m_y_indian_01', 'a_m_y_latino_01', 'a_m_m_ktown_01', 'a_m_m_hasjew_01', 'a_m_m_soucent_04', 'a_m_y_smartcaspat_01' },
    },

    rare = {
        women = { 'a_f_y_juggalo_01', 'a_f_y_epsilon_01', 'u_f_o_moviestar', 'u_f_y_princess', 'a_f_y_carclub_01', 'a_f_y_studioparty_01', 's_f_y_movprem_01' },
        men = { 'a_m_y_juggalo_01', 'a_m_y_epsilon_01', 'a_m_y_epsilon_02', 'u_m_y_hippie_01', 'u_m_m_jesus_01', 'u_m_y_imporage', 'u_m_y_mani',
            'u_m_y_rsranger_01', 'u_m_y_pogo_01', 'u_m_m_griff_01', 'u_m_o_finguru_01', 'u_m_y_baygor', 'u_m_y_party_01', 'u_m_m_spyactor',
            'u_m_y_burgerdrug_01', 'u_m_m_willyfist', 'u_m_o_filmnoir', 'u_m_y_zombie_01', 's_m_m_movspace_01', 's_m_m_movalien_01', 's_m_y_mime',
            's_m_m_strperf_01', 's_m_y_clown_01', 's_m_o_busker_01', 's_m_m_mariachi_01', 'a_m_y_breakdance_01' },
    },
}

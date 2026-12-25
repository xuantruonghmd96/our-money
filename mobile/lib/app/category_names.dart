import '../data/database.dart';
import '../l10n/app_localizations.dart';

String categoryName(AppLocalizations copy, CategoryRow category) =>
    category.name ??
    switch (category.systemKey) {
      'debt.lend' => copy.systemDebtLend,
      'debt.collect' => copy.systemDebtCollect,
      'debt.borrow' => copy.systemDebtBorrow,
      'debt.repay' => copy.systemDebtRepay,
      'expense.sent_money' => copy.systemExpenseSentMoney,
      'expense.withdraw' => copy.systemExpenseWithdraw,
      'expense.lost' => copy.systemExpenseLost,
      'expense.other' => copy.systemExpenseOther,
      'expense.food_and_drink' => copy.systemExpenseFoodAndDrink,
      'expense.food_and_drink.meals' => copy.systemExpenseFoodAndDrinkMeals,
      'expense.food_and_drink.snacks' => copy.systemExpenseFoodAndDrinkSnacks,
      'expense.insurance' => copy.systemExpenseInsurance,
      'expense.insurance.health_insurance' =>
        copy.systemExpenseInsuranceHealthInsurance,
      'expense.investment' => copy.systemExpenseInvestment,
      'expense.investment.lottery_tickets' =>
        copy.systemExpenseInvestmentLotteryTickets,
      'expense.transport' => copy.systemExpenseTransport,
      'expense.transport.maintenance' => copy.systemExpenseTransportMaintenance,
      'expense.transport.vehicle_wash' =>
        copy.systemExpenseTransportVehicleWash,
      'expense.transport.taxi' => copy.systemExpenseTransportTaxi,
      'expense.transport.oil_change' => copy.systemExpenseTransportOilChange,
      'expense.transport.traffic_fines' =>
        copy.systemExpenseTransportTrafficFines,
      'expense.transport.fuel' => copy.systemExpenseTransportFuel,
      'expense.family' => copy.systemExpenseFamily,
      'expense.family.parents' => copy.systemExpenseFamilyParents,
      'expense.family.children' => copy.systemExpenseFamilyChildren,
      'expense.family.home_repairs' => copy.systemExpenseFamilyHomeRepairs,
      'expense.family.pets' => copy.systemExpenseFamilyPets,
      'expense.entertainment' => copy.systemExpenseEntertainment,
      'expense.entertainment.food_and_drink' =>
        copy.systemExpenseEntertainmentFoodAndDrink,
      'expense.entertainment.coffee' => copy.systemExpenseEntertainmentCoffee,
      'expense.entertainment.parking' => copy.systemExpenseEntertainmentParking,
      'expense.entertainment.tickets' => copy.systemExpenseEntertainmentTickets,
      'expense.entertainment.movies' => copy.systemExpenseEntertainmentMovies,
      'expense.entertainment.accommodation' =>
        copy.systemExpenseEntertainmentAccommodation,
      'expense.entertainment.vehicle_rental' =>
        copy.systemExpenseEntertainmentVehicleRental,
      'expense.entertainment.games' => copy.systemExpenseEntertainmentGames,
      'expense.entertainment.flights' => copy.systemExpenseEntertainmentFlights,
      'expense.education' => copy.systemExpenseEducation,
      'expense.education.school_supplies' =>
        copy.systemExpenseEducationSchoolSupplies,
      'expense.education.courses' => copy.systemExpenseEducationCourses,
      'expense.education.books' => copy.systemExpenseEducationBooks,
      'expense.bills_and_utilities' => copy.systemExpenseBillsAndUtilities,
      'expense.bills_and_utilities.monthly_parking' =>
        copy.systemExpenseBillsAndUtilitiesMonthlyParking,
      'expense.bills_and_utilities.electricity' =>
        copy.systemExpenseBillsAndUtilitiesElectricity,
      'expense.bills_and_utilities.phone' =>
        copy.systemExpenseBillsAndUtilitiesPhone,
      'expense.bills_and_utilities.gas' =>
        copy.systemExpenseBillsAndUtilitiesGas,
      'expense.bills_and_utilities.internet' =>
        copy.systemExpenseBillsAndUtilitiesInternet,
      'expense.bills_and_utilities.water' =>
        copy.systemExpenseBillsAndUtilitiesWater,
      'expense.bills_and_utilities.tv' => copy.systemExpenseBillsAndUtilitiesTv,
      'expense.bills_and_utilities.house_rental' =>
        copy.systemExpenseBillsAndUtilitiesHouseRental,
      'expense.shopping' => copy.systemExpenseShopping,
      'expense.shopping.sports_equipment' =>
        copy.systemExpenseShoppingSportsEquipment,
      'expense.shopping.footwear' => copy.systemExpenseShoppingFootwear,
      'expense.shopping.home_and_living' =>
        copy.systemExpenseShoppingHomeAndLiving,
      'expense.shopping.software' => copy.systemExpenseShoppingSoftware,
      'expense.shopping.accessories' => copy.systemExpenseShoppingAccessories,
      'expense.shopping.clothing' => copy.systemExpenseShoppingClothing,
      'expense.shopping.electronics' => copy.systemExpenseShoppingElectronics,
      'expense.shopping.vehicles_and_accessories' =>
        copy.systemExpenseShoppingVehiclesAndAccessories,
      'expense.gifts_and_donations' => copy.systemExpenseGiftsAndDonations,
      'expense.gifts_and_donations.weddings' =>
        copy.systemExpenseGiftsAndDonationsWeddings,
      'expense.gifts_and_donations.lucky_money' =>
        copy.systemExpenseGiftsAndDonationsLuckyMoney,
      'expense.gifts_and_donations.gifts' =>
        copy.systemExpenseGiftsAndDonationsGifts,
      'expense.gifts_and_donations.funerals' =>
        copy.systemExpenseGiftsAndDonationsFunerals,
      'expense.gifts_and_donations.tips' =>
        copy.systemExpenseGiftsAndDonationsTips,
      'expense.gifts_and_donations.charity' =>
        copy.systemExpenseGiftsAndDonationsCharity,
      'expense.health' => copy.systemExpenseHealth,
      'expense.health.haircuts' => copy.systemExpenseHealthHaircuts,
      'expense.health.personal_care' => copy.systemExpenseHealthPersonalCare,
      'expense.health.laundry' => copy.systemExpenseHealthLaundry,
      'expense.health.medical_care' => copy.systemExpenseHealthMedicalCare,
      'expense.health.sports' => copy.systemExpenseHealthSports,
      'expense.health.medicine' => copy.systemExpenseHealthMedicine,
      'income.received_money' => copy.systemIncomeReceivedMoney,
      'income.deposit' => copy.systemIncomeDeposit,
      'income.profit' => copy.systemIncomeProfit,
      'income.other' => copy.systemIncomeOther,
      'income.sales' => copy.systemIncomeSales,
      'income.gifts_received' => copy.systemIncomeGiftsReceived,
      'income.side_work' => copy.systemIncomeSideWork,
      'income.salary' => copy.systemIncomeSalary,
      'income.bonus' => copy.systemIncomeBonus,
      _ => copy.category,
    };

String categoryTypeName(AppLocalizations copy, String type) => switch (type) {
  'income' => copy.income,
  'debt' => copy.debt,
  _ => copy.expense,
};

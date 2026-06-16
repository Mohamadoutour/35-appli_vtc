import { Component, OnInit } from '@angular/core';
import { CommonModule } from '@angular/common';
import { MatCardModule } from '@angular/material/card';
import { MatListModule } from '@angular/material/list';
import { ApiService } from '../../services/api.service';
import { Stats } from '../../models/stats.model';

@Component({
  selector: 'app-stats',
  standalone: true,
  imports: [CommonModule, MatCardModule, MatListModule],
  templateUrl: './stats.component.html',
  styleUrl: './stats.component.css'
})
export class StatsComponent implements OnInit {
  stats!: Stats;
  yearlyMileageCalculationResults: { [year: number]: any } = {}; // To store results for all years
  selectedFiscalYear: number = new Date().getFullYear(); // To store the fiscal year from settings

  constructor(private apiService: ApiService) { }

  ngOnInit(): void {
    // Load general stats
    this.apiService.getStats().subscribe(data => {
      this.stats = data;

      // Load mileage settings from local storage
      const savedSettings = localStorage.getItem('mileageSettings');
      let fiscalPower = 5; // Default value
      let isElectric = false;

      if (savedSettings) {
        const settings = JSON.parse(savedSettings);
        fiscalPower = settings.fiscalPower || fiscalPower;
        isElectric = settings.isElectric || isElectric;
        this.selectedFiscalYear = settings.fiscalYear || this.selectedFiscalYear;
      }

      // Iterate through all years in yearly_mileage_breakdown
      for (const yearStr in this.stats.yearly_mileage_breakdown) {
        const year = parseInt(yearStr, 10);
        const totalMileageForYear = this.stats.yearly_mileage_breakdown[yearStr] || 0;

        this.apiService.calculateMileage(
          totalMileageForYear,
          fiscalPower,
          isElectric,
          year
        ).subscribe(calculationResult => {
          this.yearlyMileageCalculationResults[year] = calculationResult;
          console.log(`Mileage Calculation Result for ${year}:`, calculationResult);
        });
      }
    });
  }
}

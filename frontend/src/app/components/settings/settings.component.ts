import { Component, OnInit } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule, ReactiveFormsModule } from '@angular/forms';
import { MatCardModule } from '@angular/material/card';
import { MatFormFieldModule } from '@angular/material/form-field';
import { MatSelectModule } from '@angular/material/select';
import { MatCheckboxModule } from '@angular/material/checkbox';
import { MatButtonModule } from '@angular/material/button';

@Component({
  selector: 'app-settings',
  standalone: true,
  imports: [
    CommonModule,
    FormsModule,
    ReactiveFormsModule,
    MatCardModule,
    MatFormFieldModule,
    MatSelectModule,
    MatCheckboxModule,
    MatButtonModule
  ],
  templateUrl: './settings.component.html',
  styleUrl: './settings.component.css'
})
export class SettingsComponent implements OnInit {
  fiscalPower: number = 5; // Default to 5 CV
  isElectric: boolean = false;
  fiscalYear: number = 2026; // Default to current year or latest available

  fiscalPowerOptions: number[] = [3, 4, 5, 6, 7]; // Plus will be handled in backend as 7
  fiscalYearOptions: number[] = [2024, 2025, 2026];

  ngOnInit(): void {
    this.loadSettings();
  }

  loadSettings(): void {
    const savedSettings = localStorage.getItem('mileageSettings');
    if (savedSettings) {
      const settings = JSON.parse(savedSettings);
      this.fiscalPower = settings.fiscalPower || this.fiscalPower;
      this.isElectric = settings.isElectric || this.isElectric;
      this.fiscalYear = settings.fiscalYear || this.fiscalYear;
    }
  }

  saveSettings(): void {
    const settings = {
      fiscalPower: this.fiscalPower,
      isElectric: this.isElectric,
      fiscalYear: this.fiscalYear
    };
    localStorage.setItem('mileageSettings', JSON.stringify(settings));
    alert('Paramètres sauvegardés !');
  }
}

import { Routes } from '@angular/router';
import { LocationTableComponent } from './components/location-table/location-table.component';
import { StatsComponent } from './components/stats/stats.component';
import { SettingsComponent } from './components/settings/settings.component'; // Corrected import

export const routes: Routes = [
    { path: '', component: LocationTableComponent },
    { path: 'stats', component: StatsComponent },
    { path: 'settings', component: SettingsComponent }
];
